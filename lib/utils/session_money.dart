import 'session_time.dart';

/// Pure money helpers for the session details (analytics) screen.
class SessionMoney {
  SessionMoney._();

  /// Session-doc keys where a freshly loaded doc beats a stale list row.
  static const List<String> overlayKeys = [
    'totalBuyIn',
    'buyInAmount',
    'currentStack',
    'finishedPlace',
    'fieldSize',
    'prizeWon',
    'averageGrowth',
  ];

  /// [row] (the list row the screen was opened with) overlaid with the
  /// non-null money / result fields of [doc] (cloud doc or SQLite row). A
  /// missing/zero-epoch time in the row is filled from [doc]; times are
  /// normalized to ISO strings, the shape every reader parses.
  static Map<String, dynamic> merge(
      Map<String, dynamic> row, Map<String, dynamic>? doc) {
    final out = Map<String, dynamic>.from(row);
    if (doc == null) return out;
    for (final k in overlayKeys) {
      if (doc[k] != null) out[k] = doc[k];
    }
    for (final k in const ['startTime', 'endTime']) {
      final fromRow = SessionTime.parse(out[k]);
      final t = fromRow ?? SessionTime.parse(doc[k]);
      if (t != null) out[k] = t.toIso8601String();
    }
    return out;
  }

  /// Rebuy / add-on entries of a session. [rebuys] is the stored array; when
  /// empty, rebuys are derived from [stackHistory]. A tracked session also
  /// counts its add-ons (history entries with `kind: addon` or an
  /// "Add-on:" note); their `price` is the money paid (0 on old entries).
  static List<Map<String, dynamic>> investments({
    required List<Map<String, dynamic>> rebuys,
    required List<Map<String, dynamic>> stackHistory,
    required bool tracked,
  }) {
    final out = List<Map<String, dynamic>>.from(rebuys);
    if (out.isEmpty) {
      for (final e in stackHistory) {
        if (e['changeType'] == 'rebuy') {
          out.add({
            'amount': e['changeAmount'],
            'stackSize': e['stackSize'],
            'timestamp': e['timestamp'],
          });
        }
      }
    }
    if (tracked) {
      for (final e in stackHistory) {
        if (_isAddOn(e)) {
          out.add({
            'amount': e['price'] ?? 0,
            'stackSize': e['stackSize'],
            'timestamp': e['timestamp'],
            'kind': 'addon',
          });
        }
      }
    }
    return out;
  }

  static bool _isAddOn(Map<String, dynamic> e) =>
      e['kind'] == 'addon' ||
      (e['changeType'] == 'manual_increase' &&
          (e['note']?.toString().startsWith('Add-on') ?? false));

  /// Total money invested: the stored total, or buy-in + every rebuy/add-on
  /// amount, whichever is larger (a lost write must not under-count).
  static double totalInvested({
    required Map<String, dynamic> session,
    required List<Map<String, dynamic>> investments,
  }) {
    final stored = (session['totalBuyIn'] as num?)?.toDouble() ?? 0;
    final initial = (session['buyInAmount'] as num?)?.toDouble() ?? 0;
    final sum = investments.fold<double>(
        0, (a, r) => a + ((r['amount'] as num?)?.toDouble() ?? 0));
    final calculated = initial + sum;
    return stored > calculated ? stored : calculated;
  }
}
