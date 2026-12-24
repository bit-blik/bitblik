import 'dart:async';
import 'dart:convert';

import 'package:bitblik_core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ndk/entities.dart' show Wallet;
import 'package:ndk/ndk.dart' show Ndk;
import 'package:ndk_core/shared/logger/logger.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../flow/taker_receive_invoice.dart';
import '../providers/providers.dart';
import 'api_service_nostr.dart';
import 'offer_db_service.dart';

/// Highest deposit, in percent of the offer, that is ever paid without asking.
/// Also assumed for a coordinator whose advertised percentage is unknown.
const double kMaxAutomaticBondPercent = 5;

/// `5`, `2.5`: without needless decimals.
String formatBondPercent(double percent) =>
    percent.toStringAsFixed(2).replaceFirst(RegExp(r'\.?0+$'), '');

/// The most that a coordinator advertising [percent] may ask for [offer].
int maxTakerBondSats(Offer offer, double percent) => takerBondSats(
  offer.amountSats,
  percent > 0 ? percent : kMaxAutomaticBondPercent,
);

/// Checks a deposit invoice before any wallet or QR code sees it: the amount
/// must not exceed what the coordinator advertises for this offer.
FundingInvoice validateTakerBond({
  required Offer offer,
  required TakerBondInfo bond,
  required double advertisedPercent,
  required String network,
  DateTime? now,
}) {
  final limit = maxTakerBondSats(offer, advertisedPercent);
  if (bond.amountSats <= 0 || bond.amountSats > limit) {
    throw FormatException(
      'The coordinator asked for a deposit of ${bond.amountSats} sats; '
      'at most $limit sats was expected.',
    );
  }
  return FundingInvoice.validate(
    invoice: bond.invoice ?? '',
    expectedAmountMsat: BigInt.from(bond.amountSats) * BigInt.from(1000),
    expectedPaymentHash: bond.paymentHash,
    expectedNetwork: network,
    now: now,
  );
}

class TakerBondPreferences {
  const TakerBondPreferences({this.autoPay = false, this.walletId});

  /// Pay deposits without asking.
  final bool autoPay;

  /// Wallet to pay from; null is the default spending wallet.
  final String? walletId;
}

final takerBondPreferencesProvider =
    StateNotifierProvider<TakerBondPreferencesNotifier, TakerBondPreferences>(
      (ref) => TakerBondPreferencesNotifier(),
    );

class TakerBondPreferencesNotifier extends StateNotifier<TakerBondPreferences> {
  TakerBondPreferencesNotifier() : super(const TakerBondPreferences()) {
    loaded = _load();
  }

  static const _autoPayKey = 'taker_bond_auto_pay';
  static const _walletKey = 'taker_bond_wallet_id';

  late final Future<void> loaded;

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    if (!mounted) return;
    state = TakerBondPreferences(
      autoPay: prefs.getBool(_autoPayKey) ?? false,
      walletId: prefs.getString(_walletKey),
    );
  }

  Future<void> setAutoPay(bool value) async {
    state = TakerBondPreferences(autoPay: value, walletId: state.walletId);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_autoPayKey, value);
  }

  Future<void> setWallet(String? walletId) async {
    state = TakerBondPreferences(autoPay: state.autoPay, walletId: walletId);
    final prefs = await SharedPreferences.getInstance();
    if (walletId == null) {
      await prefs.remove(_walletKey);
    } else {
      await prefs.setString(_walletKey, walletId);
    }
  }
}

List<Wallet> bondPayingWallets(Ndk? ndk) =>
    ndk?.wallets
        .getWalletsForUnit('sat')
        .where((wallet) => wallet.canSend)
        .toList() ??
    const [];

/// The wallet chosen in settings, or else the default spending wallet. A chosen
/// wallet that is gone is not replaced: the user is asked instead.
Wallet? bondWallet(Ndk? ndk, TakerBondPreferences preferences) {
  final wallets = bondPayingWallets(ndk);
  final id = preferences.walletId ?? ndk?.wallets.defaultWalletForSending?.id;
  if (id == null) return wallets.firstOrNull;
  return wallets.where((wallet) => wallet.id == id).firstOrNull;
}

/// A deposit asked from this device. One that reserved an offer is remembered
/// with its outcome; others only while something can still happen to them.
class TakerBondEntry {
  const TakerBondEntry({
    required this.offer,
    required this.takerPubkey,
    required this.paymentHash,
    required this.amountSats,
    this.bond,
    bool held = false,
  }) : _held = held;

  /// The offer as it was when the deposit was asked for.
  final Offer offer;
  final String takerPubkey;
  final String paymentHash;
  final int amountSats;

  /// Last status from the coordinator; null until the first answer.
  final TakerBondInfo? bond;
  final bool _held;

  /// It reserved the offer. Kept separately, since older coordinators do not
  /// say so once the deposit is returned.
  bool get held => _held || (bond?.wasHeld ?? false);

  bool get isFinal => bond?.isFinal() ?? false;

  TakerBondEntry withBond(TakerBondInfo bond) => TakerBondEntry(
    offer: offer,
    takerPubkey: takerPubkey,
    paymentHash: paymentHash,
    amountSats: amountSats,
    bond: bond,
    held: held,
  );

  /// The case both sides use for the private review conversation. The real
  /// offer goes on, maybe with another taker, so this names the reviewed one.
  Offer get reviewOffer => bondReviewOffer(offer, takerPubkey);

  Map<String, dynamic> toJson() => {
    'offer': offer.toJson(),
    'taker': takerPubkey,
    'hash': paymentHash,
    'amount': amountSats,
    if (held) 'held': true,
    if (bond != null) 'bond': bond!.toJson(),
  };

  static TakerBondEntry fromJson(Map<String, dynamic> json) => TakerBondEntry(
    offer: Offer.fromJson(json['offer'] as Map<String, dynamic>),
    takerPubkey: json['taker'] as String,
    paymentHash: json['hash'] as String,
    amountSats: json['amount'] as int,
    bond: TakerBondInfo.tryParse(json['bond']),
    held: json['held'] == true,
  );
}

/// Conversations are tied to an offer in dispute; see
/// [TakerBondEntry.reviewOffer].
Offer bondReviewOffer(Offer offer, String takerPubkey) => offer.copyWith(
  takerPubkey: takerPubkey,
  status: OfferStatus.dispute,
  statusRaw: OfferStatus.dispute.name,
);

/// The current identity's deposits, newest last.
final takerBondsProvider =
    StateNotifierProvider<TakerBondsNotifier, List<TakerBondEntry>>(
      (ref) => TakerBondsNotifier(ref),
    );

class TakerBondsNotifier extends StateNotifier<List<TakerBondEntry>> {
  TakerBondsNotifier(this._ref) : super(const []) {
    loaded = _load();
  }

  static const _key = 'taker_bonds_open';

  /// Finished deposits to remember; the oldest are forgotten first.
  static const _maxFinished = 200;

  final Ref _ref;
  late final Future<void> loaded;
  Future<void>? _running;

  /// Identity and coordinator pairs already asked for forgotten deposits.
  final Set<(String, String)> _restored = {};

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final entries = [
        for (final entry in prefs.getStringList(_key) ?? const <String>[])
          TakerBondEntry.fromJson(jsonDecode(entry) as Map<String, dynamic>),
      ];
      if (mounted) state = entries;
    } catch (e) {
      Logger.log.e(() => '[TakerBond] could not load deposits: $e');
    }
  }

  Future<void> _save() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_key, [
      for (final entry in state) jsonEncode(entry.toJson()),
    ]);
  }

  /// Must be stored before the deposit is paid.
  Future<void> remember(
    Offer offer,
    String takerPubkey,
    TakerBondInfo bond,
  ) async {
    await loaded;
    if (!mounted) return;
    state = [
      for (final entry in state)
        if (entry.paymentHash != bond.paymentHash) entry,
      TakerBondEntry(
        offer: offer,
        takerPubkey: takerPubkey,
        paymentHash: bond.paymentHash,
        amountSats: bond.amountSats,
        bond: bond,
      ),
    ];
    await _save();
  }

  /// The deposit that is lost if the taker leaves this offer now.
  TakerBondEntry? atStake(String offerId) => state.reversed
      .where((e) => e.offer.id == offerId)
      .where((e) => e.bond?.isAtStake ?? true)
      .firstOrNull;

  Future<void> _update(TakerBondEntry entry, TakerBondInfo? bond) async {
    if (!mounted) return;
    final before = entry.bond;
    final updated = [
      for (final other in state)
        if (other.paymentHash != entry.paymentHash)
          other
        else if (bond != null &&
            (!bond.isFinal() || other.held || bond.wasHeld))
          other.withBond(bond),
    ];
    var excess = updated.where((e) => e.isFinal).length - _maxFinished;
    state = [
      for (final other in updated)
        if (!other.isFinal || excess-- <= 0) other,
    ];
    if (bond == null ||
        before == null ||
        jsonEncode(before.toJson()) != jsonEncode(bond.toJson())) {
      await _save();
    }
  }

  /// Asks the coordinator about every open deposit, and collects those that a
  /// ruling gave back. (Others return by themselves when the hold invoice is
  /// canceled.)
  Future<void> check() =>
      _running ??= _check().whenComplete(() => _running = null);

  Future<void> _check() async {
    try {
      await loaded;
      if (!mounted) return;
      final api = await _ref.read(initializedApiServiceProvider.future);
      final me = await _ref.read(publicKeyProvider.future);
      if (!mounted || me == null) return;
      await _restore(api, me);
      for (final entry in [...state]) {
        if (!mounted) return;
        // Another identity's deposit; only that key can ask about it.
        if (entry.takerPubkey != me || entry.isFinal) continue;
        try {
          await _checkOne(api, entry);
        } catch (e) {
          Logger.log.w(() => '[TakerBond] will retry ${entry.offer.id}: $e');
        }
      }
    } catch (e) {
      Logger.log.w(() => '[TakerBond] check failed: $e');
    }
  }

  /// Finds deposits this device does not know, e.g. because the app was
  /// reinstalled. Asks each coordinator that takes deposits once per start.
  Future<void> _restore(ApiServiceNostr api, String me) async {
    final found = <TakerBondEntry>[];
    await Future.wait([
      for (final coordinator in api.discoveredCoordinators)
        if (coordinator.enabled &&
            (coordinator.info?.takerBondPercent ?? 0) > 0 &&
            !_restored.contains((me, coordinator.pubkeyHex)))
          () async {
            final pubkey = coordinator.pubkeyHex;
            try {
              for (final item in await api.listTakerBonds(pubkey)) {
                found.add(
                  TakerBondEntry(
                    offer: item.offer,
                    takerPubkey: me,
                    paymentHash: item.bond.paymentHash,
                    amountSats: item.bond.amountSats,
                    bond: item.bond,
                  ),
                );
              }
              _restored.add((me, pubkey));
            } catch (e) {
              Logger.log.w(() => '[TakerBond] no deposits from $pubkey: $e');
            }
          }(),
    ]);
    if (!mounted) return;
    final known = {for (final entry in state) entry.paymentHash};
    final missing = [
      for (final entry in found)
        if (!entry.bond!.isFinal() && known.add(entry.paymentHash)) entry,
    ];
    if (missing.isEmpty) return;
    state = [...state, ...missing];
    await _save();
  }

  Future<void> _checkOne(ApiServiceNostr api, TakerBondEntry entry) async {
    final offerId = entry.offer.id;
    final coordinator = entry.offer.coordinatorPubkey;
    final bond = (await api.getTakerBond(
      offerId,
      coordinator,
      paymentHash: entry.paymentHash,
    )).bond;
    await _update(entry, bond);
    if (bond == null || !bond.isRefundDue || !mounted) return;
    final ndk = _ref.read(ndkProvider);
    if (ndk == null) return;
    final payout = await createBestReceivingPayment(
      ndk,
      bond.amountSats,
      coordinatorSupportsBolt12:
          api
              .getCoordinatorInfoByPubkey(coordinator)
              ?.outgoingPaymentTypes
              .contains('bolt12') ??
          false,
    );
    final result = await api.claimTakerBond(
      offerId,
      coordinator,
      payout,
      paymentHash: entry.paymentHash,
    );
    if (result != null) await _update(entry, result);
  }

  Future<void> requestReview(TakerBondEntry entry, String note) async {
    final api = await _ref.read(initializedApiServiceProvider.future);
    final bond = await api.requestBondReview(
      entry.offer.id,
      entry.offer.coordinatorPubkey,
      paymentHash: entry.paymentHash,
      note: note,
    );
    if (bond != null) await _update(entry, bond);
  }
}

/// The current identity's deposits that reserved an offer, newest last.
final myDepositsProvider = Provider<List<TakerBondEntry>>((ref) {
  final me = ref.watch(publicKeyProvider).value;
  return [
    for (final entry in ref.watch(takerBondsProvider))
      if (entry.held && entry.bond != null && entry.takerPubkey == me) entry,
  ];
});

/// [myOffersProvider], plus the offers that the user lost again but that they
/// had paid a deposit for.
final myOffersWithDepositsProvider = Provider<AsyncValue<List<Offer>>>((ref) {
  final deposits = ref.watch(myDepositsProvider);
  return ref
      .watch(myOffersProvider)
      .whenData((offers) => withDepositOffers(offers, deposits));
});

List<Offer> withDepositOffers(
  List<Offer> offers,
  List<TakerBondEntry> deposits,
) {
  final latest = {for (final entry in deposits) entry.offer.id: entry};
  return [
    for (final offer in offers)
      switch (latest.remove(offer.id)) {
        final entry? when _reservationLost(offer, entry) => _lost(offer, entry),
        _ => offer,
      },
    for (final entry in latest.values)
      if (entry.bond?.isAtStake ?? false)
        entry.offer.copyWith(
          takerPubkey: entry.takerPubkey,
          status: entry.offer.status == OfferStatus.funded
              ? OfferStatus.reserved
              : null,
        )
      else
        _lost(entry.offer, entry),
  ]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}

/// The offer went back to other takers, or on to one of them, but the stored
/// copy still shows this taker's reservation.
bool _reservationLost(Offer offer, TakerBondEntry entry) {
  final bond = entry.bond!;
  final heldAt = bond.heldAt;
  final reservedAgain =
      heldAt != null &&
      offer.reservedAt != null &&
      offer.reservedAt!.isAfter(heldAt.add(const Duration(seconds: 5)));
  if (offer.takerPubkey != entry.takerPubkey ||
      bond.isAtStake ||
      offer.disputeAt != null ||
      reservedAgain) {
    return false;
  }
  const beforePayment = {
    OfferStatus.reserved,
    OfferStatus.blikReceived,
    OfferStatus.expiredBlik,
  };
  final kept = const {
    'forfeiting',
    'forfeited',
    'inReview',
  }.contains(bond.state);
  return beforePayment.contains(offer.status) ||
      kept &&
          offer.status != OfferStatus.dispute &&
          !OfferDbService.terminalStatuses.contains(offer.status);
}

/// For this taker the trade is over, whatever others do with the offer.
Offer _lost(Offer offer, TakerBondEntry entry) => offer.copyWith(
  takerPubkey: entry.takerPubkey,
  status: OfferStatus.cancelled,
);

/// Decides when [TakerBondsNotifier.check] runs. Started once by the app.
final takerBondWatcherProvider = Provider<void>((ref) {
  void check() => unawaited(ref.read(takerBondsProvider.notifier).check());

  ref.listen<Offer?>(activeOfferProvider, (previous, next) {
    if (previous?.id != next?.id || previous?.status != next?.status) check();
  });
  // Coordinators found, or deposits switched on, since the last check.
  ref.listen<String>(
    discoveredCoordinatorsProvider.select(
      (all) => [
        for (final c in all.valueOrNull ?? const <CoordinatorRecord>[])
          if (c.enabled && (c.info?.takerBondPercent ?? 0) > 0) c.pubkeyHex,
      ].join(','),
    ),
    (_, _) => check(),
  );
  final timer = Timer.periodic(const Duration(minutes: 5), (_) => check());
  StreamSubscription<bool>? connection;
  var disposed = false;
  ref.onDispose(() {
    disposed = true;
    timer.cancel();
    unawaited(connection?.cancel());
  });
  unawaited(() async {
    try {
      final api = await ref.read(initializedApiServiceProvider.future);
      if (disposed) return;
      connection = api.relayConnectionState.listen((connected) {
        if (connected) check();
      });
    } catch (e) {
      Logger.log.w(() => '[TakerBond] no connection updates: $e');
    }
  }());
});
