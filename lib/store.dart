import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:sqflite/sqflite.dart';

typedef Visit = Map<String, Object?>;

class VisitStore {
  final Database db;
  VisitStore(this.db);

  static Future<VisitStore> open() async {
    final db = await openDatabase(
      'fieldbook.db',
      version: 1,
      onCreate: (db, version) async {
        await db.execute(
          'CREATE TABLE visits(id INTEGER PRIMARY KEY, shop TEXT, outcome TEXT, note TEXT, created INTEGER, synced INTEGER DEFAULT 0)',
        );
        await db.execute(
          'CREATE TABLE inbox(id INTEGER PRIMARY KEY, shop TEXT, outcome TEXT, note TEXT, created INTEGER)',
        );
      },
    );
    return VisitStore(db);
  }

  Future<void> save(String shop, String outcome, String note) async {
    await db.insert('visits', {
      'shop': shop,
      'outcome': outcome,
      'note': note,
      'created': DateTime.now().millisecondsSinceEpoch,
    });
  }

  Future<List<Visit>> today() {
    final now = DateTime.now();
    final start = DateTime(now.year, now.month, now.day);
    final end = DateTime(now.year, now.month, now.day + 1);
    return db.query(
      'visits',
      where: 'created >= ? AND created < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'created DESC, id DESC',
    );
  }

  Future<void> sync() async {
    final pending = await db.query('visits', where: 'synced = 0');
    if (pending.isEmpty) return;
    final networks = await Connectivity().checkConnectivity();
    if (networks.contains(ConnectivityResult.none)) return;
    await deliver(
      pending,
      (visit) async {
        // Local stand-in for PUT /visits/{id}. Replays overwrite the same record.
        await db.insert(
          'inbox',
          Map.of(visit)..remove('synced'),
          conflictAlgorithm: ConflictAlgorithm.replace,
        );
      },
      (id) async {
        await db.update(
          'visits',
          {'synced': 1},
          where: 'id = ?',
          whereArgs: [id],
        );
      },
    );
  }
}

Future<void> deliver(
  List<Visit> pending,
  Future<void> Function(Visit) send,
  Future<void> Function(int) acknowledge,
) async {
  for (final visit in pending) {
    try {
      await send(visit);
      await acknowledge(visit['id'] as int);
    } on Exception {
      // Leave this row pending for the next pass. Other shops can still sync.
      continue;
    }
  }
}
