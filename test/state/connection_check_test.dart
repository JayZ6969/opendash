import 'package:flutter_test/flutter_test.dart';
import 'package:opendash/services/mock_platform_service.dart';
import 'package:opendash/state/connection_check.dart';

void main() {
  test('the check says how each lookup and GitHub by address fared', () {
    final lines = ConnectionCheck.describe(MockPlatformService().networks);
    expect(lines, contains('  Name lookups: cloudflare answers 95ms · google no answer 4001ms'));
    expect(lines, contains('  api.github.com (by address): reached (HTTP 200) · answer 280ms'));
  });

  test('GitHub by address that does not answer, and a network without the new rows', () {
    final lines = ConnectionCheck.describe([
      {
        'transport': 'mobile',
        'direct': {'host': 'api.github.com', 'stage': 'https', 'failed_ms': 8001, 'error': 'SocketTimeoutException: timeout'},
      },
      {'transport': 'wifi'},
    ]);
    expect(lines, contains('  api.github.com (by address): no answer over HTTPS 8001ms · SocketTimeoutException: timeout'));
    expect(lines.where((l) => l.contains('Name lookups')), isEmpty);
  });

  test('rows as Android sends them (maps of Object? keys) are read too', () {
    final lines = ConnectionCheck.describe([
      {
        'transport': 'mobile',
        'resolvers': <Object?>[<Object?, Object?>{'name': 'quad9', 'ok': true, 'took_ms': 2529}],
        'direct': <Object?, Object?>{'host': 'api.github.com', 'stage': 'done', 'status': 200, 'https_ms': 383},
      },
    ]);
    expect(lines, contains('  Name lookups: quad9 answers 2529ms'));
    expect(lines, contains('  api.github.com (by address): reached (HTTP 200) · answer 383ms'));
  });

  test('the update mirror is named on screen, not by its address', () {
    final lines = ConnectionCheck.describe(MockPlatformService().networks);
    expect(lines.where((l) => l.contains('workers.dev')), isEmpty);
    expect(lines.where((l) => l.startsWith('  update mirror:')), hasLength(1));
  });
}
