import 'package:sqflite/sqflite.dart';

class DatabaseHelper {
  static Database? _database;
  static const String _dbName = 'smartkhaata.db';
  static const int _dbVersion = 1;

  static Future<Database> get database async {
    _database ??= await _initDatabase();
    return _database!;
  }

  static Future<Database> _initDatabase() async {
    final dbPath = await getDatabasesPath();
    final path = '$dbPath/$_dbName';

    return await openDatabase(
      path,
      version: _dbVersion,
      onCreate: _onCreate,
    );
  }

  static Future<void> _onCreate(Database db, int version) async {
    await db.execute('''
      CREATE TABLE customers (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        name TEXT NOT NULL,
        phone TEXT,
        address TEXT,
        city TEXT,
        created_at TEXT NOT NULL,
        updated_at TEXT NOT NULL,
        is_synced INTEGER DEFAULT 0
      )
    ''');

    await db.execute('''
      CREATE TABLE transactions (
        id TEXT PRIMARY KEY,
        user_id TEXT NOT NULL,
        customer_id TEXT NOT NULL,
        amount REAL NOT NULL,
        type TEXT NOT NULL,
        note TEXT,
        invoice_url TEXT,
        date TEXT NOT NULL,
        created_at TEXT NOT NULL,
        is_synced INTEGER DEFAULT 0,
        FOREIGN KEY (customer_id) REFERENCES customers (id) ON DELETE CASCADE
      )
    ''');

    await db.execute(
        'CREATE INDEX idx_local_customers_user ON customers(user_id)');
    await db.execute(
        'CREATE INDEX idx_local_transactions_user ON transactions(user_id)');
    await db.execute(
        'CREATE INDEX idx_local_transactions_customer ON transactions(customer_id)');
  }

  // === Customer Operations ===

  static Future<void> insertCustomer(Map<String, dynamic> customer) async {
    final db = await database;
    await db.insert('customers', customer,
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> updateCustomer(Map<String, dynamic> customer) async {
    final db = await database;
    await db.update('customers', customer,
        where: 'id = ?', whereArgs: [customer['id']]);
  }

  static Future<void> deleteCustomer(String id) async {
    final db = await database;
    await db.delete('customers', where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Map<String, dynamic>>> getCustomers(String userId) async {
    final db = await database;
    return await db.query('customers',
        where: 'user_id = ?',
        whereArgs: [userId],
        orderBy: 'name ASC');
  }

  static Future<Map<String, dynamic>?> getCustomer(String id) async {
    final db = await database;
    final results =
        await db.query('customers', where: 'id = ?', whereArgs: [id]);
    return results.isNotEmpty ? results.first : null;
  }

  static Future<List<Map<String, dynamic>>> getUnsyncedCustomers() async {
    final db = await database;
    return await db
        .query('customers', where: 'is_synced = ?', whereArgs: [0]);
  }

  static Future<void> markCustomerSynced(String id) async {
    final db = await database;
    await db.update('customers', {'is_synced': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  // === Transaction Operations ===

  static Future<void> insertTransaction(
      Map<String, dynamic> transaction) async {
    final db = await database;
    await db.insert('transactions', transaction,
        conflictAlgorithm: ConflictAlgorithm.replace);
  }

  static Future<void> updateTransaction(
      Map<String, dynamic> transaction) async {
    final db = await database;
    await db.update('transactions', transaction,
        where: 'id = ?', whereArgs: [transaction['id']]);
  }

  static Future<void> deleteTransaction(String id) async {
    final db = await database;
    await db.delete('transactions', where: 'id = ?', whereArgs: [id]);
  }

  static Future<List<Map<String, dynamic>>> getTransactions(
      String userId) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT t.*, c.name as customer_name
      FROM transactions t
      LEFT JOIN customers c ON t.customer_id = c.id
      WHERE t.user_id = ?
      ORDER BY t.date DESC
    ''', [userId]);
  }

  static Future<List<Map<String, dynamic>>> getTransactionsByCustomer(
      String customerId) async {
    final db = await database;
    return await db.rawQuery('''
      SELECT t.*, c.name as customer_name
      FROM transactions t
      LEFT JOIN customers c ON t.customer_id = c.id
      WHERE t.customer_id = ?
      ORDER BY t.date DESC
    ''', [customerId]);
  }

  static Future<List<Map<String, dynamic>>> getUnsyncedTransactions() async {
    final db = await database;
    return await db
        .query('transactions', where: 'is_synced = ?', whereArgs: [0]);
  }

  static Future<void> markTransactionSynced(String id) async {
    final db = await database;
    await db.update('transactions', {'is_synced': 1},
        where: 'id = ?', whereArgs: [id]);
  }

  // === Aggregate Queries ===

  static Future<Map<String, double>> getBalanceSummary(String userId) async {
    final db = await database;
    final advanceResult = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) as total FROM transactions WHERE user_id = ? AND type = ?',
      [userId, 'advance'],
    );
    final debtResult = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) as total FROM transactions WHERE user_id = ? AND type = ?',
      [userId, 'debt'],
    );

    final totalAdvance = (advanceResult.first['total'] as num).toDouble();
    final totalDebt = (debtResult.first['total'] as num).toDouble();

    return {
      'advance': totalAdvance,
      'debt': totalDebt,
      'net': totalAdvance - totalDebt,
    };
  }

  static Future<Map<String, double>> getCustomerBalance(
      String customerId) async {
    final db = await database;
    final advanceResult = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) as total FROM transactions WHERE customer_id = ? AND type = ?',
      [customerId, 'advance'],
    );
    final debtResult = await db.rawQuery(
      'SELECT COALESCE(SUM(amount), 0) as total FROM transactions WHERE customer_id = ? AND type = ?',
      [customerId, 'debt'],
    );

    final totalAdvance = (advanceResult.first['total'] as num).toDouble();
    final totalDebt = (debtResult.first['total'] as num).toDouble();

    return {
      'advance': totalAdvance,
      'debt': totalDebt,
      'net': totalAdvance - totalDebt,
    };
  }

  // === Bulk insert for sync ===

  static Future<void> bulkInsertCustomers(
      List<Map<String, dynamic>> customers) async {
    final db = await database;
    final batch = db.batch();
    for (final customer in customers) {
      batch.insert('customers', {...customer, 'is_synced': 1},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  static Future<void> bulkInsertTransactions(
      List<Map<String, dynamic>> transactions) async {
    final db = await database;
    final batch = db.batch();
    for (final tx in transactions) {
      batch.insert('transactions', {...tx, 'is_synced': 1},
          conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  static Future<void> clearUserData(String userId) async {
    final db = await database;
    await db.delete('transactions', where: 'user_id = ?', whereArgs: [userId]);
    await db.delete('customers', where: 'user_id = ?', whereArgs: [userId]);
  }
}
