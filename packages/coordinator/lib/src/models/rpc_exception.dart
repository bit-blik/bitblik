/// An error whose [code] and [message] reach the client as they are. Any other
/// exception is wrapped in internal wording.
class RpcException implements Exception {
  final String code;
  final String message;
  const RpcException(this.code, this.message);

  @override
  String toString() => message;
}
