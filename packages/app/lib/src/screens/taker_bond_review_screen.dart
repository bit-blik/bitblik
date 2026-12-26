import 'dart:async';

import 'package:bitblik_core/core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../../i18n/gen/strings.g.dart';
import '../providers/providers.dart';
import '../services/nostr_service.dart';
import '../services/taker_bond.dart';
import '../utils/bitcoin_display.dart';
import '../widgets/dispute_conversation_card.dart';
import '../widgets/taker_bond_notices.dart';

/// A kept deposit: ask the operator to review it, then follow the review.
class TakerBondReviewScreen extends ConsumerStatefulWidget {
  const TakerBondReviewScreen({super.key, required this.paymentHash});

  static const routeName = '/deposit-review';
  static String location(String paymentHash) => '$routeName?id=$paymentHash';

  final String paymentHash;

  @override
  ConsumerState<TakerBondReviewScreen> createState() =>
      _TakerBondReviewScreenState();
}

class _TakerBondReviewScreenState extends ConsumerState<TakerBondReviewScreen> {
  static const _maxNoteLength = 1000;

  final _note = TextEditingController();
  late final Timer _refresh;
  bool _sending = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh = Timer.periodic(const Duration(seconds: 5), (timer) {
      // Right after a cancellation the outcome is seconds away.
      final waiting = _entry?.bond?.isAtStake ?? false;
      if (waiting || timer.tick % 3 == 0) _check();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) => _check());
  }

  @override
  void dispose() {
    _refresh.cancel();
    _note.dispose();
    super.dispose();
  }

  TakerBondEntry? get _entry => ref
      .read(takerBondsProvider)
      .where((e) => e.paymentHash == widget.paymentHash)
      .firstOrNull;

  void _check() {
    if (mounted) unawaited(ref.read(takerBondsProvider.notifier).check());
  }

  Future<void> _send(TakerBondEntry entry) async {
    final note = _note.text.trim();
    if (note.isEmpty || _sending) return;
    setState(() {
      _sending = true;
      _error = null;
    });
    try {
      await ref.read(takerBondsProvider.notifier).requestReview(entry, note);
    } catch (e) {
      if (mounted) {
        setState(() => _error = e is NostrException ? e.message : '$e');
      }
    } finally {
      if (mounted) setState(() => _sending = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = Translations.of(context).takerBond;
    final entry = ref
        .watch(takerBondsProvider)
        .where((e) => e.paymentHash == widget.paymentHash)
        .firstOrNull;
    final bond = entry?.bond;

    return Scaffold(
      appBar: AppBar(
        leading: BackButton(
          onPressed: () => context.canPop() ? context.pop() : context.go('/'),
        ),
        title: Text(t.reviewTitle),
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 640),
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: entry == null
                  ? Center(
                      child: Text(t.reviewOver, textAlign: TextAlign.center),
                    )
                  : bond == null || bond.isAtStake
                  ? const Center(child: CircularProgressIndicator())
                  : bond.canRequestReview()
                  ? _form(entry)
                  : bond.isInReview || bond.reviewDecidedAt != null
                  ? _conversation(entry, bond)
                  : Center(
                      child: Text(
                        bond.isRefundDue || bond.state == 'refunding'
                            ? t.reviewReturned
                            : t.reviewOver,
                        textAlign: TextAlign.center,
                      ),
                    ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _form(TakerBondEntry entry) {
    final t = Translations.of(context).takerBond;
    return ListView(
      children: [
        Text(
          t.noticeKept(amount: _amount(entry)),
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(t.reviewIntro),
        const SizedBox(height: 16),
        TextField(
          key: const Key('bond_review_note'),
          controller: _note,
          enabled: !_sending,
          minLines: 3,
          maxLines: 8,
          maxLength: _maxNoteLength,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: t.reviewHint,
            border: const OutlineInputBorder(),
          ),
        ),
        if (_error != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              _error!,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        FilledButton(
          key: const Key('bond_review_send'),
          onPressed: _sending || _note.text.trim().isEmpty
              ? null
              : () => unawaited(_send(entry)),
          child: _sending
              ? const SizedBox.square(
                  dimension: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              : Text(t.reviewSend),
        ),
      ],
    );
  }

  /// Stays readable after the ruling, which the operator may have explained.
  Widget _conversation(TakerBondEntry entry, TakerBondInfo bond) {
    final translations = Translations.of(context);
    final t = translations.takerBond;
    final open = bond.isInReview;
    final result = depositResult(translations, bond);
    final endsAt = bond.reviewEndsAt?.toLocal();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          open
              ? t.noticeInReview(amount: _amount(entry))
              : '${t.result.title} ${_amount(entry)}: ${result.label}',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        Text(
          open
              ? t.reviewWaiting(
                  date: endsAt == null
                      ? '-'
                      : MaterialLocalizations.of(
                          context,
                        ).formatMediumDate(endsAt),
                )
              : bond.isRefundDue || bond.state == 'refunding'
              ? t.reviewReturned
              : result.info,
        ),
        const SizedBox(height: 12),
        Expanded(
          child: DisputeConversationCard(
            // Any status but a dispute makes it read-only.
            offer: open
                ? entry.reviewOffer
                : entry.reviewOffer.copyWith(status: OfferStatus.cancelled),
            fillAvailableHeight: true,
          ),
        ),
      ],
    );
  }

  String _amount(TakerBondEntry entry) => formatBitcoinAmount(
    context,
    ref.read(bitcoinDisplayUnitProvider),
    entry.amountSats,
  );
}
