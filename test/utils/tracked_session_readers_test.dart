import 'package:flutter_test/flutter_test.dart';
import 'package:poker_logger/services/local_storage_service.dart';
import 'package:poker_logger/utils/session_money.dart';
import 'package:poker_logger/utils/session_time.dart';

class _FakeTimestamp {
  final DateTime d;
  _FakeTimestamp(this.d);
  DateTime toDate() => d;
}

void main() {
  group('SessionTime (Home row: "235947h 31m" / "Jan 1" bug)', () {
    test('uses startTime when createdAt is missing (tracked / SQLite row)', () {
      final row = {
        'startTime': '2026-11-29T20:00:00.000',
        'endTime': '2026-11-29T23:31:00.000',
      };
      expect(SessionTime.start(row), DateTime(2026, 11, 29, 20));
      expect(SessionTime.durationText(row), '3h 31m');
    });

    test('startTime wins over a createdAt that disagrees', () {
      final row = {
        'createdAt': '2026-01-01T00:00:00.000',
        'startTime': '2026-11-29T20:00:00.000',
      };
      expect(SessionTime.start(row), DateTime(2026, 11, 29, 20));
    });

    test('no end time (running) has no duration, never an epoch one', () {
      final row = {'startTime': '2026-11-29T20:00:00.000', 'endTime': null};
      expect(SessionTime.duration(row), isNull);
      expect(SessionTime.durationText(row), isNull);
    });

    test('a 2000-01-01 / epoch default is not a real time', () {
      final row = {
        'startTime': DateTime(2000).toIso8601String(),
        'endTime': '2026-11-30T10:00:00.000',
      };
      expect(SessionTime.start(row), isNull);
      expect(SessionTime.durationText(row), isNull);
      expect(SessionTime.parse(DateTime.fromMillisecondsSinceEpoch(0)), isNull);
    });

    test('end before start gives no duration', () {
      final row = {
        'startTime': '2026-11-29T20:00:00.000',
        'endTime': '2026-11-29T19:00:00.000',
      };
      expect(SessionTime.durationText(row), isNull);
    });

    test('reads a Firestore Timestamp (duck-typed)', () {
      final row = {
        'startTime': _FakeTimestamp(DateTime(2026, 11, 29, 20)),
        'endTime': _FakeTimestamp(DateTime(2026, 11, 29, 20, 45)),
      };
      expect(SessionTime.durationText(row), '45m');
    });
  });

  group('SessionMoney (details: Finished / Cash-out / Total invested)', () {
    final staleRow = <String, dynamic>{
      'sessionType': 'tracked',
      'gameType': 'tournament',
      'buyInAmount': 100.0,
      'totalBuyIn': 100.0,
      'startTime': '2026-11-29T20:00:00.000',
      'endTime': null,
    };

    test('a stale list row is overlaid with the saved result', () {
      final doc = {
        'totalBuyIn': 250.0,
        'finishedPlace': 3,
        'fieldSize': 40,
        'prizeWon': 600.0,
        'endTime': '2026-11-29T23:00:00.000',
      };
      final m = SessionMoney.merge(staleRow, doc);
      expect(m['finishedPlace'], 3);
      expect(m['fieldSize'], 40);
      expect(m['prizeWon'], 600.0);
      expect(m['totalBuyIn'], 250.0);
      expect(SessionTime.durationText(m), '3h 0m');
    });

    test('null doc fields never erase row values', () {
      final m = SessionMoney.merge(staleRow, {'prizeWon': null});
      expect(m['totalBuyIn'], 100.0);
      expect(m.containsKey('prizeWon'), isFalse);
    });

    test('tracked add-ons and rebuys are all counted', () {
      final history = <Map<String, dynamic>>[
        {'changeType': 'initial', 'stackSize': 10000},
        {
          'changeType': 'manual_increase',
          'changeAmount': 5000,
          'price': 50.0,
          'kind': 'addon',
          'note': 'Add-on: 5000 chips (\$50)'
        },
        {'changeType': 'rebuy', 'changeAmount': 100.0, 'stackSize': 10000},
      ];
      final inv = SessionMoney.investments(
          rebuys: const [], stackHistory: history, tracked: true);
      expect(inv.length, 2);
      final total = SessionMoney.totalInvested(
          session: {'buyInAmount': 100.0, 'totalBuyIn': 100.0},
          investments: inv);
      expect(total, 250.0);
    });

    test('add-on saved before price existed counts by note; total uses the '
        'stored totalBuyIn', () {
      final history = <Map<String, dynamic>>[
        {
          'changeType': 'manual_increase',
          'changeAmount': 5000,
          'note': 'Add-on: 5000 chips (\$50)'
        },
      ];
      final inv = SessionMoney.investments(
          rebuys: const [], stackHistory: history, tracked: true);
      expect(inv.length, 1);
      expect(
          SessionMoney.totalInvested(
              session: {'buyInAmount': 100.0, 'totalBuyIn': 150.0},
              investments: inv),
          150.0);
    });

    test('freeroll: 0 buy-in totals 0, and a paid add-on still counts', () {
      expect(
          SessionMoney.totalInvested(
              session: {'buyInAmount': 0.0, 'totalBuyIn': 0.0},
              investments: const []),
          0.0);
      expect(
          SessionMoney.totalInvested(session: {
            'buyInAmount': 0.0,
            'totalBuyIn': 0.0
          }, investments: [
            {'amount': 50.0}
          ]),
          50.0);
    });

    test('full (non-tracked) sessions keep the old rule: add-ons not derived',
        () {
      final inv = SessionMoney.investments(rebuys: const [], stackHistory: [
        {'changeType': 'manual_increase', 'kind': 'addon', 'price': 5}
      ], tracked: false);
      expect(inv, isEmpty);
    });
  });

  test('decodeRebuys reads SQLite JSON text and tolerates garbage', () {
    expect(
        LocalStorageService.decodeRebuys('[{"amount":100.0,"stackSize":1}]')
            .single['amount'],
        100.0);
    expect(LocalStorageService.decodeRebuys('not json'), isEmpty);
    expect(LocalStorageService.decodeRebuys(null), isEmpty);
  });
}
