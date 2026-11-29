import 'package:kifdamari/database/database_helper.dart';
import 'package:kifdamari/database/entity/tab_entity.dart';
import 'package:sqflite/sqflite.dart';

class TabDao {
  Future<Database> get _db async => await DatabaseHelper.instance.database;

  Future<List<TabEntity>> getAllTabs() async {
    final db = await _db;
    final result = await db.query('tab', orderBy: 'tab_order ASC');
    return result.map((map) => TabEntity.fromMap(map)).toList();
  }

  Future<int> insertTab(TabEntity tab) async {
    final db = await _db;
    return await db.insert('tab', tab.toMap());
  }

  Future<int> updateTab(TabEntity tab) async {
    final db = await _db;
    return await db.update(
      'tab',
      tab.toMap(),
      where: 'id = ?',
      whereArgs: [tab.id],
    );
  }
  
  Future<int> deleteTab(int id) async {
    final db = await _db;
    return await db.delete(
      'tab',
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  /// 複数のタブと、その中の棋譜をまとめて削除する。
  Future<void> deleteTabs(List<int> ids) async {
    if (ids.isEmpty) return;
    final db = await _db;
    final placeholders = List.filled(ids.length, '?').join(',');
    await db.transaction((txn) async {
      await txn.delete(
        'kif',
        where: 'tab_id IN ($placeholders)',
        whereArgs: ids,
      );
      await txn.delete(
        'tab',
        where: 'id IN ($placeholders)',
        whereArgs: ids,
      );
    });
  }

  Future<void> updateTabOrder(int id, int newOrder) async {
    final db = await _db;
    await db.update(
      'tab',
      {'tab_order': newOrder},
      where: 'id = ?',
      whereArgs: [id],
    );
  }

  Future<int> getMaxTabOrder() async {
    final db = await _db;
    final result = await db.rawQuery('SELECT MAX(tab_order) as max_order FROM tab');
    final maxOrder = result.first['max_order'];
    if (maxOrder == null) {
      return 0;
    }    
    return maxOrder as int;
  }

  Future<int> countTabByName(String name) async {
    final db = await _db;
    final result = await db.rawQuery(
      'SELECT COUNT(*) as count FROM tab WHERE title = ?',
      [name],
    );
    if (result.isNotEmpty) {
      return result.first['count'] as int;
    }
    return 0;
  }

  Future<void> updateAllTabOrders(List<TabEntity> tabs) async {
    final db = await _db;
    await db.transaction((txn) async {
      for (int i = 0; i < tabs.length; i++) {
        await txn.update(
          'tab',
          {'tab_order': i},
          where: 'id = ?',
          whereArgs: [tabs[i].id],
        );
      }
    });
  }
}
