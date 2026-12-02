import 'package:grpc/grpc.dart';

/// The `diagnostics_server` methods OpenDash calls. A reduced server (seen
/// on a Gen 2 with MoveOS 4) answers one it lacks with UNIMPLEMENTED at
/// once, and only that answer says it is absent: a timeout or a dropped
/// link never does.
abstract final class DiagMethod {
  static const execute = 'ExecuteADBCommand';
  static const init = 'Init';
  static const write = 'WriteCanFrame';
}

bool isUnimplemented(Object e) => e is GrpcError && e.code == StatusCode.unimplemented;

/// Thrown instead of calling a method this scooter's server does not have.
class DiagMethodAbsent implements Exception {
  const DiagMethodAbsent(this.method);
  final String method;

  @override
  String toString() => '$method absent';
}
