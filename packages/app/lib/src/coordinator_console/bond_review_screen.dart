part of 'dispute_queue_screen.dart';

/// Open deposit reviews above the offers. Takes no space without any.
class _BondReviewQueue extends StatelessWidget {
  const _BondReviewQueue({
    required this.reviews,
    required this.total,
    required this.error,
    required this.unreadTracker,
    required this.onOpen,
  });

  final List<BondReview> reviews;
  final int total;
  final String? error;
  final _DisputeUnreadTracker unreadTracker;
  final void Function(BondReview) onOpen;

  @override
  Widget build(BuildContext context) {
    if (error != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12),
        child: Text(
          'Deposit reviews could not be loaded: $error',
          style: TextStyle(color: Theme.of(context).colorScheme.error),
        ),
      );
    }
    if (reviews.isEmpty) return const SizedBox.shrink();
    return AnimatedBuilder(
      animation: unreadTracker,
      builder: (context, _) => ExpansionTile(
        initiallyExpanded: true,
        leading: const Icon(Icons.savings_outlined, color: Colors.orange),
        title: Text('Deposit reviews ($total)'),
        subtitle: total > reviews.length
            ? Text('Showing the ${reviews.length} oldest')
            : null,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.sizeOf(context).height * 0.35,
            ),
            child: ListView(
              shrinkWrap: true,
              children: [
                for (final review in reviews)
                  ListTile(
                    title: Text(
                      '${review.bond.amountSats} sats · ${review.note}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    subtitle: Text(
                      'Decide by ${_reviewDate(review.bond.reviewEndsAt)} · '
                      '${review.offer.id}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        if (unreadTracker
                                .laneMessageIds(
                                  review.offer.id,
                                  review.takerPubkey,
                                )
                                .length
                            case final unread when unread > 0)
                          Badge.count(count: unread),
                        const Icon(Icons.chevron_right),
                      ],
                    ),
                    onTap: () => onOpen(review),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

String _reviewDate(DateTime? value) =>
    value == null ? '-' : _formatLocalDate(value);

class _BondReviewScreen extends StatefulWidget {
  const _BondReviewScreen({
    required this.repository,
    required this.unreadTracker,
    required this.review,
  });

  final DisputeCaseRepository repository;
  final _DisputeUnreadTracker unreadTracker;
  final BondReview review;

  @override
  State<_BondReviewScreen> createState() => _BondReviewScreenState();
}

class _BondReviewScreenState extends State<_BondReviewScreen> {
  bool deciding = false;

  BondReview get review => widget.review;

  Future<void> decide({required bool returnBond}) async {
    final sats = review.bond.amountSats;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(returnBond ? 'Return the deposit?' : 'Keep the deposit?'),
        content: Text(
          returnBond
              ? 'The taker gets $sats sats back. '
                    'This cannot be undone.'
              : 'The coordinator keeps $sats sats. The taker cannot ask again. '
                    'This cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(returnBond ? 'Return deposit' : 'Keep deposit'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => deciding = true);
    final messenger = ScaffoldMessenger.of(context);
    try {
      await widget.repository.resolveBondReview(review, returnBond: returnBond);
    } catch (error) {
      messenger.showSnackBar(SnackBar(content: Text(error.toString())));
      if (mounted) setState(() => deciding = false);
      return;
    }
    final notified = await widget.repository.notifyBondReview(
      review,
      returnBond: returnBond,
    );
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          notified
              ? 'Decided; the taker was notified.'
              : 'Decided, but the message to the taker was not delivered.',
        ),
      ),
    );
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final offer = review.offer;
    final record = review.record;
    int count(String key) => record[key] ?? 0;
    return Scaffold(
      appBar: AppBar(title: Text('Deposit review ${offer.id}')),
      body: SafeArea(
        top: false,
        child: Column(
          children: [
            if (deciding) const LinearProgressIndicator(),
            Flexible(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Deposit ${review.bond.amountSats} sats · offer '
                      '${offer.amountSats} sats · ${offer.fiatAmount} '
                      '${offer.fiatCurrency}',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    Text(
                      'Offer is now: ${review.offerState}. This ruling does '
                      'not affect it.',
                    ),
                    Text(
                      'Without a ruling the deposit stays kept on '
                      '${_reviewDate(review.bond.reviewEndsAt)}.',
                    ),
                    const SizedBox(height: 8),
                    const Text('Taker says:'),
                    SelectableText(
                      review.note,
                      style: Theme.of(context).textTheme.bodyLarge,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'This taker here: ${count('completed_trades')} completed '
                      'trades · ${count('deposits')} deposits, '
                      '${count('deposits_kept')} kept · '
                      '${count('reviews')} reviews, '
                      '${count('reviews_returned')} returned',
                    ),
                    const SizedBox(height: 8),
                    for (final row in review.history)
                      Text(
                        '${_time(row['created_at'])}  '
                        '${row['event'] ?? 'timeout'} → ${row['to_state']}'
                        '${row['maker_note'] == null ? '' : '\n    Maker says: ${row['maker_note']}'}',
                      ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: _ConversationLane(
                dispute: CoordinatorDisputeCase(
                  offer: offer,
                  stateHistory: review.history,
                  makerRefundInvoiceReady: false,
                  paymentBackendType: '',
                  paymentBackendAvailable: false,
                  makerRefundSats: 0,
                  takerPayoutSats: 0,
                  takerBond: review.bond,
                ),
                participantPubkey: review.takerPubkey,
                repository: widget.repository,
                unreadTracker: widget.unreadTracker,
                isActive: true,
                unreadMessageIds: widget.unreadTracker.laneMessageIds(
                  offer.id,
                  review.takerPubkey,
                ),
                onMessagesDisplayed: () => widget.unreadTracker.markLaneRead(
                  offer.id,
                  review.takerPubkey,
                ),
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: deciding
                        ? null
                        : () => decide(returnBond: false),
                    icon: const Icon(Icons.block),
                    label: const Text('Keep deposit'),
                  ),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: deciding ? null : () => decide(returnBond: true),
                    icon: const Icon(Icons.undo),
                    label: const Text('Return deposit'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  static String _time(Object? iso) {
    final value = DateTime.tryParse('$iso');
    return value == null ? '-' : _formatLocalDate(value);
  }
}
