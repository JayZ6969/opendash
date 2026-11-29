import '../models/wifi_name.dart';

final _mac = RegExp(r'\b[0-9A-Fa-f]{2}(?:[:-][0-9A-Fa-f]{2}){5}\b');
final _ipv4 = RegExp(r'\b\d{1,3}(?:\.\d{1,3}){3}\b');
final _ipv6 = RegExp(r'[0-9A-Fa-f]{0,4}(?::[0-9A-Fa-f]{0,4}){2,7}(?:%\w+)?');

/// What a log line may say about the rider's network and whereabouts. A
/// log is pulled and passed on, so nothing in it may single out a person, a
/// household or a place. `ScooterSurvey.shown` is the rule for values
/// from the stock service; this is the rule for what Android reports.
abstract final class LogPrivacy {
  /// A DNS server address: an IPv4 one stays (a router's private address,
  /// or a carrier's or a public resolver's); an IPv6 one keeps its first
  /// two groups, which name the provider and not the line.
  static String dnsServer(String address) {
    if (!address.contains(':')) return address;
    final groups = address.split(':').where((g) => g.isNotEmpty).take(2).join(':');
    return '$groups::';
  }

  /// A private DNS host name: the provider stays, a first label that can
  /// be an account's own (`abc123.dns.example.io`) goes.
  static Object? privateDns(Object? name) {
    if (name is! String || name == 'off' || name == 'auto') return name;
    final labels = name.split('.');
    return labels.length < 3 ? name : '*.${labels.skip(1).join('.')}';
  }

  /// `networks` as `platform.networkCheck` and `Net.kt` report them, for
  /// the log. The screen keeps the full values.
  static List<Object?> networks(List<Object?> networks) => [
        for (final n in networks)
          if (n is Map)
            {
              for (final MapEntry(:key, :value) in n.entries)
                key: switch (key) {
                  'dns' => [for (final a in value is List ? value : const []) a is String ? dnsServer(a) : a],
                  'private_dns' => privateDns(value),
                  _ => value,
                },
            }
          else
            n,
      ];

  /// The connected Wi-Fi network: whether Android named it and why not.
  /// Never the name, nor its signal, which with a name would single out a
  /// place.
  static Map<String, Object?> wifiName(WifiName w) => {'known': w.known, 'reason': w.reason.wire};

  /// A sunrise or sunset as the scooter reports it (`yyyy-MM-dd HH:mm:ss`),
  /// to the quarter hour: the second it sets is a position.
  static Object? sunTime(Object? value) {
    if (value is! String) return value == null ? null : 'unreadable';
    final m = RegExp(r'^(\d{4}-\d{2}-\d{2}) (\d{2}):(\d{2})').firstMatch(value);
    if (m == null) return 'unreadable';
    final minute = int.parse(m.group(3)!) ~/ 15 * 15;
    return '${m.group(1)} ${m.group(2)}:${minute.toString().padLeft(2, '0')}';
  }

  /// Text from Android or the network layer, with every address taken out:
  /// an exception names the head unit's own address as readily as the
  /// server's. `LogText.addresses` in Kotlin is the same rule.
  static String addresses(String text) => text
      .replaceAll(_mac, '<mac>')
      .replaceAll(_ipv4, '<address>')
      .replaceAllMapped(_ipv6, (m) {
        final s = m[0]!;
        return s.contains('::') || ':'.allMatches(s).length >= 3 ? '<address>' : s;
      });

  /// An error for the log: its type and its message, without addresses.
  static String error(Object e) => '${e.runtimeType}: ${addresses('$e')}';
}
