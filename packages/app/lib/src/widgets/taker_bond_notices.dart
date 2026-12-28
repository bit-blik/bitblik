import 'package:bitblik_core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../i18n/gen/strings.g.dart';
import '../providers/providers.dart';
import '../screens/taker_bond_review_screen.dart';
import '../services/taker_bond.dart';
import '../utils/bitcoin_display.dart';

enum BondLossChoice {
  /// Do not leave the offer.
  stay,
  cancel,
  cancelAndReview,
}

/// Before a taker leaves an offer: says which deposit that costs. Without a
/// deposit there is nothing to ask, and the answer is [BondLossChoice.cancel].
Future<BondLossChoice> confirmBondLoss(
  BuildContext context,
  WidgetRef ref,
  Offer offer, {
  required bool reviewable,
  String? stayLabel,
}) async {
  final entry = ref.read(takerBondsProvider.notifier).atStake(offer.id);
  if (entry == null) return BondLossChoice.cancel;
  final amount = formatBitcoinAmount(
    context,
    ref.read(bitcoinDisplayUnitProvider),
    entry.amountSats,
  );
  final choice = await showDialog<BondLossChoice>(
    context: context,
    builder: (context) {
      final t = Translations.of(context).takerBond;
      final error = Theme.of(context).colorScheme.error;
      return AlertDialog(
        icon: Icon(Icons.savings_outlined, color: error, size: 40),
        title: Text(t.loseTitle(amount: amount)),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(
                reviewable ? '${t.loseBody}\n\n${t.loseReview}' : t.loseBody,
              ),
              const SizedBox(height: 20),
              FilledButton(
                key: const Key('bond_loss_stay'),
                onPressed: () => Navigator.pop(context, BondLossChoice.stay),
                child: Text(stayLabel ?? t.stay, textAlign: TextAlign.center),
              ),
              if (reviewable)
                OutlinedButton(
                  key: const Key('bond_loss_review'),
                  onPressed: () =>
                      Navigator.pop(context, BondLossChoice.cancelAndReview),
                  child: Text(t.cancelAndReview, textAlign: TextAlign.center),
                ),
              TextButton(
                key: const Key('bond_loss_cancel'),
                style: TextButton.styleFrom(foregroundColor: error),
                onPressed: () => Navigator.pop(context, BondLossChoice.cancel),
                child: Text(t.cancelAndLose, textAlign: TextAlign.center),
              ),
            ],
          ),
        ),
      );
    },
  );
  return choice ?? BondLossChoice.stay;
}

/// Where to go after leaving the offer that [entry] was paid for.
String locationAfterCancel(BondLossChoice choice, TakerBondEntry? entry) =>
    choice == BondLossChoice.cancelAndReview && entry != null
    ? TakerBondReviewScreen.location(entry.paymentHash)
    : '/';

/// Deposits that need the taker's attention, or that they wait for.
class TakerBondNotices extends ConsumerWidget {
  const TakerBondNotices({super.key, this.padding = EdgeInsets.zero});

  /// Applied only when there is something to show.
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final me = ref.watch(publicKeyProvider).value;
    final entries = [
      for (final entry in ref.watch(takerBondsProvider))
        if (entry.takerPubkey == me &&
            entry.bond != null &&
            _text(context, entry, '') != null)
          entry,
    ];
    if (entries.isEmpty) return const SizedBox.shrink();
    final unit = ref.watch(bitcoinDisplayUnitProvider);
    return Padding(
      padding: padding,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (final entry in entries)
            Card(
              child: ListTile(
                leading: const Icon(Icons.savings_outlined),
                title: Text(
                  _text(
                    context,
                    entry,
                    formatBitcoinAmount(context, unit, entry.amountSats),
                  )!,
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () => context.push(
                  TakerBondReviewScreen.location(entry.paymentHash),
                ),
              ),
            ),
        ],
      ),
    );
  }

  static String? _text(
    BuildContext context,
    TakerBondEntry entry,
    String amount,
  ) {
    final t = Translations.of(context).takerBond;
    final bond = entry.bond!;
    if (bond.canRequestReview()) return t.noticeKept(amount: amount);
    if (bond.isInReview) return t.noticeInReview(amount: amount);
    if (bond.isRefundDue || bond.state == 'refunding') {
      return t.noticeReturning(amount: amount);
    }
    return null;
  }
}

/// What became of a deposit, in one word and in one sentence.
({String label, String info, Color color}) depositResult(
  Translations translations,
  TakerBondInfo bond,
) {
  final t = translations.takerBond.result;
  return switch (bond.state) {
    'pending' ||
    'held' => (label: t.held, info: t.heldInfo, color: Colors.blue),
    'released' || 'refunded' => (
      label: t.returned,
      info: t.returnedInfo,
      color: Colors.green,
    ),
    'releasing' || 'refundDue' || 'refunding' => (
      label: t.returning,
      info: t.returningInfo,
      color: Colors.green,
    ),
    'securing' ||
    'secured' => (label: t.dispute, info: t.disputeInfo, color: Colors.orange),
    'inReview' => (
      label: t.inReview,
      info: t.inReviewInfo,
      color: Colors.orange,
    ),
    _ => (
      label: t.kept,
      info: bond.reviewDecidedAt != null
          ? t.keptAfterReviewInfo
          : bond.canRequestReview()
          ? t.keptReviewableInfo
          : t.keptInfo,
      color: Colors.redAccent,
    ),
  };
}

/// One line for lists: the deposit and its result.
class DepositResultLine extends ConsumerWidget {
  const DepositResultLine(this.entry, {super.key});

  final TakerBondEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final result = depositResult(t, entry.bond!);
    final amount = formatBitcoinAmount(
      context,
      ref.watch(bitcoinDisplayUnitProvider),
      entry.amountSats,
    );
    return Row(
      children: [
        Icon(Icons.savings_outlined, size: 14, color: result.color),
        const SizedBox(width: 4),
        Expanded(
          child: Text(
            '${t.takerBond.result.title} $amount: ${result.label}',
            style: TextStyle(
              fontSize: 12,
              color: result.color,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}

/// For the details of an offer: the deposit, its result and what it means.
class DepositResultCard extends ConsumerWidget {
  const DepositResultCard(this.entry, {super.key});

  final TakerBondEntry entry;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = Translations.of(context);
    final bond = entry.bond!;
    final result = depositResult(t, bond);
    final review = bond.canRequestReview()
        ? t.takerBond.result.askReview
        : bond.isInReview || bond.reviewDecidedAt != null
        ? t.takerBond.reviewTitle
        : null;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(Icons.savings_outlined, color: result.color),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${t.takerBond.result.title} ${formatBitcoinAmount(context, ref.watch(bitcoinDisplayUnitProvider), entry.amountSats)}',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  result.label,
                  key: const Key('deposit_result'),
                  style: TextStyle(
                    color: result.color,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(result.info),
            if (review != null)
              Align(
                alignment: AlignmentDirectional.centerEnd,
                child: TextButton(
                  key: const Key('deposit_review'),
                  onPressed: () => context.push(
                    TakerBondReviewScreen.location(entry.paymentHash),
                  ),
                  child: Text(review),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
