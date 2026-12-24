import 'package:bech32/bech32.dart';
import 'package:bitblik_coordinator/src/models/invoice_details.dart';
import 'package:bitblik_coordinator/src/models/invoice_status.dart';
import 'package:mockito/mockito.dart';

/// A decodable BOLT11 invoice (unsigned) with a final CLTV delta of [cltv], or
/// without that field when null. [seed] makes distinct invoices.
/// Dated 1970 unless [createdAt] is given. [hrp] carries the amount: `lnbc15u` is 1500 sats.
String holdInvoice(
    {int? cltv = 144,
    int seed = 1,
    String hrp = 'lnbc15u',
    DateTime? createdAt}) {
  final timestamp =
      createdAt == null ? seed : createdAt.millisecondsSinceEpoch ~/ 1000;
  final words = <int>[
    for (var i = 6; i >= 0; i--) (timestamp >> (5 * i)) & 31,
  ];
  words.addAll([
    1, 1, 20, // payment hash
    for (var i = 0; i < 52; i++)
      seed < 32 ? seed : (seed >> (5 * (i % 6))) & 31,
  ]);
  if (cltv != null) {
    words.addAll([24, 0, 2, cltv >> 5, cltv & 31]);
  }
  words.addAll(List.filled(104, 0)); // signature
  return const Bech32Codec().encode(Bech32(hrp, words), 10000);
}

/// Stubs the answer of [wallet] (any payment service mock) about the maker's
/// hold invoice.
void stubHold(
  dynamic wallet, {
  InvoiceStatus status = InvoiceStatus.ACCEPTED,
  int? settleDeadline,
  int? height,
  String? error,
}) {
  when(wallet.lookupInvoice(paymentHashHex: anyNamed('paymentHashHex')))
      .thenAnswer((call) async => InvoiceDetails(
          paymentHash: call.namedArguments[#paymentHashHex] as String,
          status: status,
          settleDeadline: settleDeadline,
          error: error));
  when(wallet.getBlockHeight()).thenAnswer((_) async => height);
}
