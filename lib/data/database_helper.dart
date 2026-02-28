import 'dart:io' show Platform;
import 'package:path/path.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';
import '../models/expense.dart';
import '../models/bank.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._privateConstructor();
  static Database? _database;

  DatabaseHelper._privateConstructor();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDatabase();
    return _database!;
  }

  Future<Database> _initDatabase() async {
    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    String path = join(await getDatabasesPath(), 'gastitos.db');
    return await openDatabase(
      path,
      version: 4,
      onCreate: _onCreate,
      onUpgrade: _onUpgrade,
    );
  }

  // ---------- Schema ----------

  Future _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE banks(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        name TEXT,
        color INTEGER
      )
    ''');

    await db.execute('''
      CREATE TABLE expenses(
        id INTEGER PRIMARY KEY AUTOINCREMENT,
        date TEXT,
        amount INTEGER,
        groupA TEXT,
        groupB TEXT,
        description TEXT,
        bank_id INTEGER,
        batch_id TEXT,
        FOREIGN KEY (bank_id) REFERENCES banks (id)
      )
    ''');
  }

  Future _onUpgrade(Database db, int oldVersion, int newVersion) async {
    if (oldVersion < 2) {
      await db.execute("ALTER TABLE expenses ADD COLUMN description TEXT");
    }
    if (oldVersion < 3) {
      await db.execute('''
        CREATE TABLE IF NOT EXISTS banks(
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          name TEXT
        )
      ''');
      await db.execute("ALTER TABLE expenses ADD COLUMN bank_id INTEGER");
      // parent_id was added in v3 but replaced by batch_id in v4
      try {
        await db.execute("ALTER TABLE expenses ADD COLUMN parent_id INTEGER");
      } catch (_) {}
    }
    if (oldVersion < 4) {
      // Add color to banks
      try {
        await db.execute("ALTER TABLE banks ADD COLUMN color INTEGER");
      } catch (_) {}
      // Add batch_id to expenses
      try {
        await db.execute("ALTER TABLE expenses ADD COLUMN batch_id TEXT");
      } catch (_) {}
    }
  }

  // ---------- Bank CRUD ----------

  Future<int> insertBank(Bank bank) async {
    Database db = await instance.database;
    return await db.insert('banks', bank.toMap());
  }

  Future<List<Bank>> getAllBanks() async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.query('banks');
    return List.generate(maps.length, (i) => Bank.fromMap(maps[i]));
  }

  Future<int> updateBank(Bank bank) async {
    Database db = await instance.database;
    return await db.update(
      'banks',
      bank.toMap(),
      where: 'id = ?',
      whereArgs: [bank.id],
    );
  }

  Future<void> deleteBank(int id) async {
    Database db = await instance.database;
    // Nullify bank_id in all expenses that reference this bank
    await db.update(
      'expenses',
      {'bank_id': null},
      where: 'bank_id = ?',
      whereArgs: [id],
    );
    await db.delete('banks', where: 'id = ?', whereArgs: [id]);
  }

  // ---------- Expense CRUD ----------

  Future<int> insertExpense(Expense expense) async {
    Database db = await instance.database;
    return await db.insert('expenses', expense.toMap());
  }

  /// Insert a batch of expenses in a single transaction (for splits).
  Future<void> insertExpenseBatch(List<Expense> expenses) async {
    Database db = await instance.database;
    Batch batch = db.batch();
    for (var expense in expenses) {
      batch.insert('expenses', expense.toMap());
    }
    await batch.commit(noResult: true);
  }

  Future<int> deleteExpense(int id) async {
    Database db = await instance.database;
    return await db.delete('expenses', where: 'id = ?', whereArgs: [id]);
  }

  /// Delete all expenses sharing the same batchId.
  Future<int> deleteExpenseBatch(String batchId) async {
    Database db = await instance.database;
    return await db.delete(
      'expenses',
      where: 'batch_id = ?',
      whereArgs: [batchId],
    );
  }

  Future<List<Expense>> getExpensesByMonth(String yyyyMM) async {
    Database db = await instance.database;
    String filter;
    if (yyyyMM.contains('-')) {
      filter = yyyyMM;
    } else {
      filter = "${yyyyMM.substring(0, 4)}-${yyyyMM.substring(4)}";
    }

    final List<Map<String, dynamic>> maps = await db.query(
      'expenses',
      where: 'date LIKE ?',
      whereArgs: ['$filter%'],
      orderBy: 'date DESC, batch_id ASC',
    );

    return List.generate(maps.length, (i) => Expense.fromMap(maps[i]));
  }

  Future<int> getMonthTotal(String yyyyMM) async {
    Database db = await instance.database;
    String filter;
    if (yyyyMM.contains('-')) {
      filter = yyyyMM;
    } else {
      filter = "${yyyyMM.substring(0, 4)}-${yyyyMM.substring(4)}";
    }

    final result = await db.rawQuery(
      'SELECT SUM(amount) as total FROM expenses WHERE date LIKE ?',
      ['$filter%'],
    );

    if (result.isNotEmpty && result.first['total'] != null) {
      return result.first['total'] as int;
    }
    return 0;
  }

  // ---------- Autocomplete queries ----------

  Future<List<String>> getDistinctGroupA() async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT DISTINCT groupA FROM expenses ORDER BY groupA',
    );
    return List.generate(maps.length, (i) => maps[i]['groupA'] as String);
  }

  Future<List<String>> getDistinctGroupB({String? filterA}) async {
    Database db = await instance.database;
    if (filterA != null && filterA.isNotEmpty) {
      final List<Map<String, dynamic>> maps = await db.rawQuery(
        'SELECT DISTINCT groupB FROM expenses WHERE groupA = ? ORDER BY groupB',
        [filterA],
      );
      return List.generate(maps.length, (i) => maps[i]['groupB'] as String);
    } else {
      final List<Map<String, dynamic>> maps = await db.rawQuery(
        'SELECT DISTINCT groupB FROM expenses ORDER BY groupB',
      );
      return List.generate(maps.length, (i) => maps[i]['groupB'] as String);
    }
  }

  /// Subcategories that historically belong to a given category.
  Future<List<String>> getSubcategoriesFor(String category) async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT DISTINCT groupB FROM expenses WHERE groupA = ? ORDER BY groupB',
      [category],
    );
    return List.generate(maps.length, (i) => maps[i]['groupB'] as String);
  }

  Future<List<String>> getAllDescriptions() async {
    Database db = await instance.database;
    final List<Map<String, dynamic>> maps = await db.rawQuery(
      'SELECT DISTINCT description FROM expenses WHERE description IS NOT NULL AND description != "" ORDER BY description',
    );
    return List.generate(maps.length, (i) => maps[i]['description'] as String);
  }
}
