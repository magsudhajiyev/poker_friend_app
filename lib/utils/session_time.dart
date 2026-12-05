/// Reads session start / end / duration from a session map (Firestore row,
/// SQLite row or a mix). Tolerates `DateTime`, ISO strings and Firestore
/// `Timestamp` (duck-typed, no Firebase import). A missing or unparseable
/// time is null, NEVER an epoch or 2000-01-01 default: such a default made
/// the Home row show "235947h 31m" and a "Jan 1" tag for tracked sessions.
class SessionTime {
  SessionTime._();

  /// A time before this is a default/garbage value, not a real session.
  static final DateTime _earliest = DateTime(2001);

  static DateTime? parse(Object? v) {
    DateTime? t;
    if (v is DateTime) {
      t = v;
    } else if (v is String) {
      t = DateTime.tryParse(v);
    } else if (v != null && v.runtimeType.toString().contains('Timestamp')) {
      try {
        t = (v as dynamic).toDate() as DateTime;
      } catch (_) {}
    }
    if (t == null || t.isBefore(_earliest)) return null;
    return t;
  }

  /// `startTime` first (every session has it), then `createdAt`, `timestamp`.
  static DateTime? start(Map<String, dynamic> s) =>
      parse(s['startTime']) ?? parse(s['createdAt']) ?? parse(s['timestamp']);

  static DateTime? end(Map<String, dynamic> s) => parse(s['endTime']);

  /// End minus start; null when either is missing or the end is before the
  /// start (a running session has no duration yet).
  static Duration? duration(Map<String, dynamic> s) {
    final a = start(s);
    final b = end(s);
    if (a == null || b == null || b.isBefore(a)) return null;
    return b.difference(a);
  }

  /// "2h 5m" / "45m", or null when there is no valid duration.
  static String? durationText(Map<String, dynamic> s) {
    final d = duration(s);
    if (d == null) return null;
    return d.inHours > 0 ? '${d.inHours}h ${d.inMinutes % 60}m' : '${d.inMinutes}m';
  }
}
