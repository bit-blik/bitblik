import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../i18n/gen/strings.g.dart';
import '../providers/providers.dart';
import '../services/taker_bond.dart';
import '../widgets/taker_bond_notices.dart';

class TakerBondSettingsScreen extends ConsumerStatefulWidget {
  const TakerBondSettingsScreen({super.key});

  static const routeName = '/settings/deposit';

  @override
  ConsumerState<TakerBondSettingsScreen> createState() =>
      _TakerBondSettingsScreenState();
}

class _TakerBondSettingsScreenState
    extends ConsumerState<TakerBondSettingsScreen> {
  Future<void> _connectWallet() async {
    await context.push('/wallet');
    // Shows the wallet that was just connected.
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context);
    final preferences = ref.watch(takerBondPreferencesProvider);
    final notifier = ref.read(takerBondPreferencesProvider.notifier);
    final wallets = bondPayingWallets(ref.watch(ndkProvider));

    return Scaffold(
      appBar: AppBar(title: Text(t.takerBond.settingsTitle)),
      body: ListView(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Text(t.takerBond.settingsIntro),
          ),
          const TakerBondNotices(
            padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
          ),
          if (wallets.isEmpty)
            ListTile(
              key: const Key('taker_bond_connect_wallet'),
              leading: const Icon(Icons.account_balance_wallet_outlined),
              title: Text(t.takerBond.noWallet),
              trailing: const Icon(Icons.chevron_right),
              onTap: _connectWallet,
            ),
          SwitchListTile(
            title: Text(t.takerBond.autoPay),
            subtitle: Text(
              t.takerBond.autoPayDescription(
                percent: kMaxAutomaticBondPercent.toStringAsFixed(0),
              ),
            ),
            value: preferences.autoPay,
            onChanged: notifier.setAutoPay,
          ),
          if (preferences.autoPay && wallets.isNotEmpty) ...[
            ListTile(title: Text(t.takerBond.payFrom), dense: true),
            for (final (id, name) in [
              (null, t.takerBond.defaultWallet),
              for (final wallet in wallets) (wallet.id, wallet.name),
            ])
              RadioListTile<String?>(
                value: id,
                groupValue: preferences.walletId,
                title: Text(name),
                onChanged: notifier.setWallet,
              ),
          ],
        ],
      ),
    );
  }
}
