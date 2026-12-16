import 'package:drift/drift.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../domain/engine/pay_cycle.dart';
import 'database_providers.dart';

class Planning {
  final bool needsBalance;
  final int? target;
  final DateTime? savingsUpdated, regular, moved;
  Planning(QueryRow row)
    : needsBalance = row.read<int>('needs_balance') == 1,
      target = row.readNullable<int>('savings_target'),
      savingsUpdated = _date(row, 'savings_updated'),
      regular = _date(row, 'regular_date'),
      moved = _date(row, 'moved_date');

  static DateTime? _date(QueryRow row, String key) {
    final value = row.readNullable<int>(key);
    return value == null ? null : DateTime.fromMillisecondsSinceEpoch(value);
  }

  PayCycle cycle(DateTime now, int day) =>
      PayCycle.at(now, day, replaced: regular, replacement: moved);
}

final previousScheduleProvider = StreamProvider.autoDispose
    .family<Map<int, int>, DateTime>((ref, previous) {
      final db = ref.watch(databaseProvider);
      return db
          .customSelect(
            'SELECT commitment_id,scheduled FROM cycle_dues WHERE start=?',
            variables: [Variable.withInt(previous.millisecondsSinceEpoch)],
            readsFrom: {db.userProfileTable},
          )
          .watch()
          .map(
            (rows) => {
              for (final row in rows)
                row.read<int>('commitment_id'): row.read<int>('scheduled'),
            },
          );
    });

final planningProvider = StreamProvider<Planning>((ref) {
  final db = ref.watch(databaseProvider);
  return db
      .customSelect(
        'SELECT * FROM planning',
        readsFrom: {db.userProfileTable, db.accountsTable},
      )
      .watchSingle()
      .map(Planning.new);
});
