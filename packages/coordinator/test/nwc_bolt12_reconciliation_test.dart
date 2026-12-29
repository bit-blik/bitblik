import 'package:bitblik_core/core.dart';
import 'package:bitblik_coordinator/src/models/payment_status.dart';
import 'package:bitblik_coordinator/src/services/nwc_service.dart';
import 'package:mockito/mockito.dart';
import 'package:ndk/domain_layer/usecases/nwc/nwc_notification.dart';
import 'package:ndk/ndk.dart';
import 'package:test/test.dart';

const _key = '1f68b05c0c5d7cd1bb356de77f38a18a4ceff4a48c51c30460e71bb9be1ed2a7';
const _offer = 'lno1zcss9mk8y3wkklfvevcrszlmu23kfrxh49px20665dqwmn4p72pksese';
const _attempt = '11111111-2222-3333-4444-555555555555';

class _Connection extends Fake implements NwcConnection {
  @override
  Set<String> get permissions => {
        'make_hold_invoice',
        'settle_hold_invoice',
        'cancel_hold_invoice',
        'pay',
        'list_transactions',
      };

  @override
  GetInfoResponse? get info => null;

  @override
  NostrWalletConnectUri get uri => NostrWalletConnectUri.parseConnectionUri(
      'nostr+walletconnect://$_key?relay=wss://example.com&secret=$_key');

  @override
  Stream<NwcNotification> get holdInvoiceStateStream => const Stream.empty();
}

class _Nwc extends Fake implements Nwc {
  @override
  Future<NwcConnection> connect(
    String uri, {
    bool doGetInfoMethod = false,
    bool requireGetInfoResponse = false,
    bool useETagForEachRequest = false,
    bool ignoreCapabilitiesCheck = false,
    Function(String?)? onError,
    Duration? timeout,
  }) async =>
      _Connection();
}

class _Ndk extends Fake implements Ndk {
  @override
  final Nwc nwc = _Nwc();
}

class _History extends Fake implements Nwc321Client {
  final List<Map<String, dynamic>> transactions;
  _History(this.transactions);

  @override
  Future<List<Map<String, dynamic>>> listTransactions(
    NwcConnection connection, {
    int? from,
    int? until,
    int limit = 20,
    int offset = 0,
    bool unpaid = true,
    String type = 'outgoing',
    Duration timeout = const Duration(seconds: 20),
  }) async =>
      transactions;
}

/// A payment record as wallets list it: it has `payment_type`, while
/// `instruction_type` is only in the reply to `pay`.
Map<String, dynamic> _record({
  String state = 'failed',
  String paymentType = 'bolt12',
  String attempt = _attempt,
}) =>
    {
      'type': 'outgoing',
      'state': state,
      'transaction_id': 'tx1',
      'payment_type': paymentType,
      'amount': 100000,
      'fees_paid': 2000,
      'created_at': DateTime.now().millisecondsSinceEpoch ~/ 1000,
      'metadata': {'bitblik_attempt': attempt},
      if (state == 'failed') 'failure_reason': 'InvoiceRequestExpired',
    };

void main() {
  Future<dynamic> reconcile(List<Map<String, dynamic>> transactions) async {
    final service = NwcService(
        nwcUri: 'unused', ndk: _Ndk(), nwc321: _History(transactions));
    await service.connect();
    return service.reconcileOutgoingOffer(
        offer: _offer, paymentAttemptId: _attempt);
  }

  test('a payout that timed out here is found failed in the wallet', () async {
    final result = await reconcile([_record()]);
    expect(result?.status, PaymentStatus.FAILED);
    expect(result?.paymentError, 'InvoiceRequestExpired');
  });

  test('a payout that timed out here is found paid in the wallet', () async {
    final result = await reconcile([_record(state: 'settled')]);
    expect(result?.status, PaymentStatus.SUCCEEDED);
    expect(result?.feeSat, 2);
  });

  test('a payment still under way stays pending', () async {
    final result = await reconcile([_record(state: 'pending')]);
    expect(result?.status, PaymentStatus.PENDING);
  });

  test('instruction_type is accepted too', () async {
    final record = _record()
      ..remove('payment_type')
      ..['instruction_type'] = 'bolt12';
    expect((await reconcile([record]))?.status, PaymentStatus.FAILED);
  });

  test('other payments never decide the payout', () async {
    expect(
        await reconcile([
          _record(attempt: 'another attempt'),
          _record(paymentType: 'bolt11'),
        ]),
        isNull);
  });
}
