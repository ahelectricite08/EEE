import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:dvcr/screens/admin/tabs/matchs/fff_sync_now_card.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime(2026, 12, 14, 10);

  test('jamais synchronisé', () {
    expect(
      fffSyncStatusLine(null).text,
      'Jamais synchronisé (cron PC / téléphone admin).',
    );
  });

  test('résumé du dernier run appareil (legacy sans lastOkAt)', () {
    final line = fffSyncStatusLine({
      'device': {
        'ok': true,
        'at': Timestamp.fromDate(now.subtract(const Duration(minutes: 12))),
        'matchesWritten': 24,
        'rankingJournee': 13,
        'fetchFail': 0,
      },
    }, now: now);
    expect(line.isError, isFalse);
    expect(line.text, 'Dernière synchro il y a 12 min · 24 fiche(s) match · classement J13');
  });

  test('échec API FFF signalé', () {
    final line = fffSyncStatusLine({
      'device': {
        'ok': false,
        'at': Timestamp.fromDate(now.subtract(const Duration(hours: 2))),
      },
    }, now: now);
    expect(line.isError, isTrue);
    expect(line.text, 'Dernier essai il y a 2 h : API FFF injoignable, rien modifié.');
  });

  test('lastOkAt script frais', () {
    final line = fffSyncStatusLine({
      'lastOkAt': Timestamp.fromDate(now.subtract(const Duration(minutes: 40))),
      'lastOkSource': 'script',
      'script': {
        'ok': true,
        'matchesWritten': 3,
        'rankingJournee': 13,
      },
    }, now: now);
    expect(line.isError, isFalse);
    expect(line.text, contains('cron/PC'));
    expect(line.text, contains('il y a 40 min'));
  });

  test('lastOkAt stale > 6 h', () {
    final line = fffSyncStatusLine({
      'lastOkAt': Timestamp.fromDate(now.subtract(const Duration(hours: 8))),
      'lastOkSource': 'script',
      'script': {'ok': true, 'matchesWritten': 1},
    }, now: now);
    expect(line.isError, isTrue);
    expect(line.text, contains('Sync en retard'));
  });
}
