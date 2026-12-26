import 'package:bitblik_core/core.dart';
import 'dart:ui' show ImageFilter;
import 'package:flutter/foundation.dart' show kDebugMode, kIsWeb;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:ndk_core/shared/nips/nip19/nip19.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../i18n/gen/strings.g.dart';
import '../providers/providers.dart';
import '../services/taker_bond.dart' show formatBondPercent;
import '../utils/bitcoin_display.dart';
import '../widgets/bolt12_badge.dart';
import '../widgets/premium_info.dart';

/// Details for a single coordinator, reachable by tapping its name/logo
/// anywhere in the app. Shows metadata and — crucially — the **relays in use**
/// (its NIP-65 list, or the discovery relays it was seen on as a fallback)
/// with their live connection state.
class CoordinatorDetailsScreen extends ConsumerStatefulWidget {
  static const routeName = '/coordinator';

  final String pubkey;

  const CoordinatorDetailsScreen({super.key, required this.pubkey});

  @override
  ConsumerState<CoordinatorDetailsScreen> createState() =>
      _CoordinatorDetailsScreenState();
}

class _CoordinatorDetailsScreenState
    extends ConsumerState<CoordinatorDetailsScreen> {
  bool _showUntrustedLogo = false;
  bool _refreshing = false;

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final record = ref.watch(coordinatorRecordByPubkeyProvider(widget.pubkey));
    final debugInfoSourcesAsync = ref.watch(
      coordinatorInfoEventSourcesProvider(widget.pubkey),
    );
    final connectivity = ref.watch(relayConnectivityProvider);
    final bitcoinDisplayUnit = ref.watch(bitcoinDisplayUnitProvider);
    final debugInfoSources = debugInfoSourcesAsync.maybeWhen(
      data: (sources) =>
          sources.isNotEmpty ? sources : (record?.discoverySources ?? const []),
      orElse: () => record?.discoverySources ?? const [],
    );

    final name = record?.name ?? t.coordinator.details.title;
    final icon = record?.icon;
    final allowLogo = record != null && (record.enabled || _showUntrustedLogo);
    final nostrProfileId = record == null ? null : _nostrProfileId(record);

    return Scaffold(
      appBar: AppBar(title: Text(t.coordinator.details.title)),
      body: RefreshIndicator(
        onRefresh: () => _refresh(ref),
        child: record == null
            ? ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: const [
                  SizedBox(height: 200),
                  Center(child: CircularProgressIndicator()),
                ],
              )
            : ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(16),
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _logoArea(
                        context,
                        icon,
                        allowRemoteLogo: allowLogo,
                        canReveal:
                            record.icon != null &&
                            record.icon!.isNotEmpty &&
                            !record.enabled &&
                            !_showUntrustedLogo,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: Theme.of(context).textTheme.titleLarge
                                  ?.copyWith(fontWeight: FontWeight.w600),
                            ),
                            if (record.version.isNotEmpty ||
                                record.supportsBolt12Payouts)
                              Wrap(
                                spacing: 8,
                                runSpacing: 5,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  if (record.version.isNotEmpty)
                                    Text(
                                      'v${record.version}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodySmall
                                          ?.copyWith(color: Colors.grey),
                                    ),
                                  if (record.supportsBolt12Payouts)
                                    const Bolt12Badge(),
                                ],
                              ),
                          ],
                        ),
                      ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          _statusChip(context, t, record.responsive),
                          // Offline/unknown status may just be stale — offer
                          // an explicit refresh (same as the pull-down
                          // gesture) for mouse/desktop users.
                          if (record.responsive != true)
                            _refreshing
                                ? const Padding(
                                    padding: EdgeInsets.only(left: 8),
                                    child: SizedBox(
                                      width: 18,
                                      height: 18,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    ),
                                  )
                                : IconButton(
                                    icon: const Icon(Icons.refresh, size: 20),
                                    visualDensity: VisualDensity.compact,
                                    tooltip: MaterialLocalizations.of(
                                      context,
                                    ).refreshIndicatorSemanticLabel,
                                    onPressed: () async {
                                      setState(() => _refreshing = true);
                                      try {
                                        await _refresh(ref);
                                      } finally {
                                        if (mounted) {
                                          setState(() => _refreshing = false);
                                        }
                                      }
                                    },
                                  ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  _infoRow(
                    context,
                    t.coordinator.details.makerFee,
                    '${record.makerFee.toStringAsFixed(2)}%',
                  ),
                  _infoRow(
                    context,
                    t.coordinator.details.takerFee,
                    '${record.takerFee.toStringAsFixed(2)}%',
                  ),
                  if (record.info case final info?
                      when info.takerBondPercent > 0)
                    _infoRow(
                      context,
                      t.takerBond.settingsTitle,
                      '${formatBondPercent(info.takerBondPercent)}%',
                    ),
                  _infoRow(
                    context,
                    t.coordinator.details.amountRange,
                    formatBitcoinRange(
                      context,
                      bitcoinDisplayUnit,
                      record.minAmountSats,
                      record.maxAmountSats,
                    ),
                  ),
                  if (record.premiumRange.allowsDiscount)
                    _infoRow(
                      context,
                      t.coordinator.details.premiumRange,
                      '${formatSignedPremium(record.premiumRange.min)}% – '
                          '${formatSignedPremium(record.premiumRange.max)}%',
                      onInfoTap: () => _showInfoDialog(
                        context,
                        t.coordinator.details.premiumRange,
                        t.coordinator.details.premiumRangeInfoBody,
                      ),
                    )
                  else if (record.maxPremium > 0)
                    _infoRow(
                      context,
                      t.coordinator.details.maxPremium,
                      '${record.maxPremium.toStringAsFixed(1).replaceAll(RegExp(r'\\.0$'), '')}%',
                      onInfoTap: () => _showInfoDialog(
                        context,
                        t.coordinator.details.maxPremiumInfoTitle,
                        t.coordinator.details.maxPremiumInfoBody,
                      ),
                    ),
                  if (record.reservationSeconds > 0)
                    _infoRow(
                      context,
                      t.coordinator.details.reservationTime,
                      '${record.reservationSeconds}s',
                    ),
                  if (record.paymentSystem != null)
                    _infoRow(
                      context,
                      t.coordinator.details.paymentSystem,
                      _paymentSystemDisplay(t, record.paymentSystem!),
                    ),
                  if (record.currencies.isNotEmpty)
                    _infoRow(
                      context,
                      t.coordinator.details.currencies,
                      record.currencies.join(', '),
                    ),
                  _infoRow(
                    context,
                    t.coordinator.details.yourOffers,
                    '${record.localFinishedCount}',
                  ),
                  _infoRow(
                    context,
                    t.coordinator.details.successfulOffers,
                    '${record.networkFinishedCount}',
                  ),
                  ..._notificationLinksSection(context, t, record),
                  const Divider(height: 32),

                  // ── Relays in use ────────────────────────────────────────
                  Text(
                    t.coordinator.details.relaysInUse,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    t.coordinator.details.relaysInUseHint,
                    style: Theme.of(
                      context,
                    ).textTheme.bodySmall?.copyWith(color: Colors.grey),
                  ),
                  const SizedBox(height: 8),
                  if (record.relays.isEmpty)
                    Text(
                      t.coordinator.details.noRelays,
                      style: const TextStyle(color: Colors.grey),
                    )
                  else
                    ...record.relays.map(
                      (relay) => _relayTile(context, relay, connectivity),
                    ),

                  if (kDebugMode) ...[
                    const SizedBox(height: 24),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.orange),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'DEBUG · 15125 sources',
                            style: TextStyle(
                              color: Colors.orange[700],
                              fontWeight: FontWeight.w700,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Relays that served this coordinator\'s kind-15125 '
                            'on the most recent live query. Pull to refresh to '
                            're-fetch. Empty = record came from disk cache.',
                            style: TextStyle(
                              color: Colors.orange[700],
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 8),
                          if (debugInfoSources.isEmpty)
                            const Text(
                              '(none — no live query since startup)',
                              style: TextStyle(
                                color: Colors.grey,
                                fontStyle: FontStyle.italic,
                              ),
                            )
                          else
                            ...debugInfoSources.map(
                              (src) => Padding(
                                padding: const EdgeInsets.symmetric(
                                  vertical: 2,
                                ),
                                child: Text(
                                  src,
                                  style: const TextStyle(
                                    fontFamily: 'monospace',
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],

                  const SizedBox(height: 24),
                  if (nostrProfileId != null)
                    OutlinedButton.icon(
                      icon: const Icon(Icons.open_in_new, size: 16),
                      label: Text(t.coordinator.details.openNostrProfile),
                      onPressed: () => _openNjump(nostrProfileId),
                    ),
                  if (record.termsOfUsageNaddr != null) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      icon: const Icon(Icons.description_outlined, size: 16),
                      label: Text(t.coordinator.details.termsOfUsage),
                      onPressed: () => _openNjump(record.termsOfUsageNaddr!),
                    ),
                  ],
                ],
              ),
      ),
    );
  }

  /// Pull-to-refresh for this coordinator only.
  ///
  /// Fast path: refresh discovery relays, re-fetch this coordinator's
  /// kind-15125 + NIP-65 from discovery relays, then run a bounded-time
  /// `get_info` health probe.
  Future<void> _refresh(WidgetRef ref) async {
    final registry = ref.read(apiServiceProvider).coordinatorRegistry;
    await registry.refreshCoordinator(widget.pubkey);
  }

  /// "🇵🇱 Poland · BLIK" for a coordinator's payment system id, with the
  /// country name localized via its ISO code.
  String _paymentSystemDisplay(Translations t, String id) {
    final ps = paymentSystemById(id);
    final country = t['settings.paymentSystem.countries.${ps.country}'];
    final name = country is String ? country : ps.country;
    return '${ps.flag} $name · ${ps.label}';
  }

  Widget _logoArea(
    BuildContext context,
    String? icon, {
    required bool allowRemoteLogo,
    required bool canReveal,
  }) {
    return InkWell(
      onTap: canReveal ? _confirmRevealLogo : null,
      borderRadius: BorderRadius.circular(6),
      child: SizedBox(
        width: 56,
        child: Center(child: _logo(icon, 48, allowRemoteLogo: allowRemoteLogo)),
      ),
    );
  }

  Widget _logo(String? icon, double size, {required bool allowRemoteLogo}) {
    if (allowRemoteLogo && icon != null && icon.isNotEmpty) {
      return icon.startsWith('http')
          ? Image.network(
              icon,
              width: size,
              height: size,
              errorBuilder: (_, _, _) => Icon(Icons.account_circle, size: size),
            )
          : Image.asset(icon, width: size, height: size);
    }
    if (icon != null && icon.isNotEmpty) {
      final image = icon.startsWith('http')
          ? Image.network(
              icon,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(Icons.account_circle, size: size),
            )
          : Image.asset(
              icon,
              width: size,
              height: size,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Icon(Icons.account_circle, size: size),
            );
      return ClipRRect(
        borderRadius: BorderRadius.circular(6),
        child: ImageFiltered(
          imageFilter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
          child: image,
        ),
      );
    }
    return Icon(Icons.account_circle, size: size);
  }

  Future<void> _confirmRevealLogo() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Show coordinator logo?'),
        content: const Text(
          'This coordinator is disabled. Reveal its published logo anyway?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Show'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) {
      setState(() => _showUntrustedLogo = true);
    }
  }

  Widget _infoRow(
    BuildContext context,
    String label,
    String value, {
    VoidCallback? onInfoTap,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          GestureDetector(
            onTap: onInfoTap,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(label, style: const TextStyle(color: Colors.grey)),
                if (onInfoTap != null) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.info_outline, size: 16, color: Colors.grey),
                ],
              ],
            ),
          ),
          Flexible(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(fontWeight: FontWeight.w500),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusChip(BuildContext context, Translations t, bool? responsive) {
    final (color, label) = switch (responsive) {
      true => (Colors.green, t.coordinator.details.statusOnline),
      false => (Colors.redAccent, t.coordinator.details.statusOffline),
      null => (Colors.amber, t.coordinator.details.statusUnknown),
    };
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(shape: BoxShape.circle, color: color),
        ),
        const SizedBox(width: 6),
        Text(label, style: TextStyle(color: color, fontSize: 12)),
      ],
    );
  }

  Widget _relayTile(
    BuildContext context,
    String relay,
    Map<String, RelayStatus> connectivity,
  ) {
    final normalized = normalizeRelayUrl(relay);
    RelayStatus? status;
    for (final entry in connectivity.entries) {
      if (normalizeRelayUrl(entry.key) == normalized) {
        status = entry.value;
        break;
      }
    }
    final color = switch (status?.state) {
      RelayConnectionState.connected => Colors.green,
      RelayConnectionState.connecting => Colors.blue,
      RelayConnectionState.reconnecting => Colors.orange,
      RelayConnectionState.disconnected => Colors.red,
      null => Colors.grey,
    };
    final shortUrl = relay.replaceFirst('wss://', '').replaceFirst('ws://', '');
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Container(
            width: 10,
            height: 10,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              shortUrl,
              style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }

  void _showInfoDialog(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: Text(MaterialLocalizations.of(dialogContext).okButtonLabel),
          ),
        ],
      ),
    );
  }

  /// Channel/notification links for this coordinator. Only the coordinator's
  /// own advertised links — no bundled defaults, so a coordinator that
  /// advertises none shows no notification section.
  Map<String, String> _resolveChannelLinks(CoordinatorRecord record) {
    return record.channelLinks;
  }

  String _messengerLabel(Translations t, String id) {
    switch (id) {
      case 'telegram':
        return t.home.notifications.telegram;
      case 'matrix':
        return t.home.notifications.matrix;
      case 'simplex':
        return t.home.notifications.simplex;
      case 'signal':
        return t.home.notifications.signal;
      default:
        return id;
    }
  }

  /// A row of tappable icon+label per configured messenger for [links].
  Widget _linksWrap(Translations t, Map<String, String> links) {
    return Wrap(
      spacing: 20,
      runSpacing: 12,
      children: [
        for (final id in CoordinatorInfo.messengerIds)
          if (links[id] != null && links[id]!.isNotEmpty)
            InkWell(
              onTap: () => launchUrl(
                Uri.parse(links[id]!),
                mode: LaunchMode.externalApplication,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    width: 24,
                    height: 24,
                    child: ClipOval(
                      child: Image.asset('assets/$id.png', fit: BoxFit.contain),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(_messengerLabel(t, id)),
                  const SizedBox(width: 4),
                  const Icon(Icons.open_in_new, size: 14, color: Colors.grey),
                ],
              ),
            ),
      ],
    );
  }

  /// Bank label for [bankId] on this coordinator's market, or the id itself.
  String _bankLabel(CoordinatorRecord record, String bankId) {
    final ps = paymentSystemById(record.paymentSystem);
    final instrument =
        ps.instrumentFor(OfferCategory.atm) ?? ps.instrumentFor(null);
    return instrument?.bankById(bankId)?.label ?? bankId;
  }

  /// "Get notified" section: the market-wide links, then a group per bank that
  /// advertises its own channels (takers join the ones for banks they hold).
  List<Widget> _notificationLinksSection(
    BuildContext context,
    Translations t,
    CoordinatorRecord record,
  ) {
    final links = _resolveChannelLinks(record);
    final bankLinks = record.bankChannelLinks;
    if (links.isEmpty && bankLinks.isEmpty) return const [];

    final titleStyle = Theme.of(
      context,
    ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w600);
    // With per-bank channels, every group gets a consistent scope header ABOVE
    // its links ("All banks" / "<Bank> only"), so the user can tell at a glance
    // which channel notifies for everything vs one bank. With no bank channels,
    // no header is needed — the links are unambiguous.
    final hasBankScopes = bankLinks.isNotEmpty;

    return [
      const Divider(height: 32),
      Text(t.home.notifications.title, style: titleStyle),
      const SizedBox(height: 12),
      if (links.isNotEmpty) ...[
        if (hasBankScopes)
          _scopeHeader(
            context,
            Icons.public,
            Text(t.home.notifications.scopeAllBanks),
          ),
        _linksWrap(t, links),
      ],
      for (final entry in bankLinks.entries) ...[
        const SizedBox(height: 18),
        _scopeHeader(
          context,
          Icons.account_balance,
          _boldBankInScope(
            context,
            t.home.notifications.scopeBankOnly(
              bank: _bankLabel(record, entry.key),
            ),
            _bankLabel(record, entry.key),
          ),
        ),
        _linksWrap(t, entry.value),
      ],
    ];
  }

  /// A scope sub-header: an accent icon + label, sitting above its link row.
  Widget _scopeHeader(BuildContext context, IconData icon, Widget label) {
    final color = Theme.of(context).colorScheme.primary;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(icon, size: 16, color: color),
          const SizedBox(width: 6),
          Flexible(
            child: DefaultTextStyle.merge(
              style: Theme.of(context).textTheme.labelLarge?.copyWith(
                color: color,
                fontWeight: FontWeight.w600,
              ),
              child: label,
            ),
          ),
        ],
      ),
    );
  }

  /// Renders [full] with only [bank] bold (word order stays correct across
  /// languages — "${bank} only" / "Nur ${bank}" / "Len ${bank}").
  Widget _boldBankInScope(BuildContext context, String full, String bank) {
    final idx = full.indexOf(bank);
    if (idx < 0) return Text(full);
    return Text.rich(
      TextSpan(
        children: [
          TextSpan(text: full.substring(0, idx)),
          TextSpan(
            text: bank,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: full.substring(idx + bank.length)),
        ],
      ),
    );
  }

  Future<void> _openNjump(String idOrAddr) async {
    final url = 'https://njump.to/$idOrAddr';
    await launchUrl(Uri.parse(url), mode: LaunchMode.externalApplication);
  }

  String? _nostrProfileId(CoordinatorRecord record) {
    final advertisedNpub = record.info?.nostrNpub?.trim();
    if (advertisedNpub != null && advertisedNpub.isNotEmpty) {
      return advertisedNpub;
    }
    try {
      return Nip19.encodePubKey(record.pubkeyHex);
    } catch (_) {
      return null;
    }
  }
}

/// Navigate to [CoordinatorDetailsScreen] for [pubkey] (hex). Accepts npub too.
void openCoordinatorDetails(BuildContext context, String pubkey) {
  var hex = pubkey;
  if (pubkey.startsWith('npub')) {
    try {
      hex = Nip19.decode(pubkey);
    } catch (_) {}
  }
  final location = '${CoordinatorDetailsScreen.routeName}/$hex';
  // Pushed (not go) so the back button returns to the originating flow.
  if (kIsWeb) {
    context.go(location);
  } else {
    context.push(location);
  }
}
