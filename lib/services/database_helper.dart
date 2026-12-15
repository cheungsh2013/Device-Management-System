import 'dart:async';
import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';
import '../models/device.dart';

class DatabaseHelper {
  static final DatabaseHelper instance = DatabaseHelper._init();
  static Database? _database;

  DatabaseHelper._init();

  Future<Database> get database async {
    if (_database != null) return _database!;
    _database = await _initDB('devices.db');
    return _database!;
  }

  Future<Database> _initDB(String filePath) async {
    final dbPath = await getDatabasesPath();
    final path = join(dbPath, filePath);

    return await openDatabase(
      path,
      version: 1,
      onCreate: _createDB,
    );
  }

  Future<void> _createDB(Database db, int version) async {
    await db.execute('''
    CREATE TABLE devices(
      id TEXT PRIMARY KEY,
      name TEXT NOT NULL,
      deviceModel TEXT NOT NULL,
      serialNumber TEXT NOT NULL,
      type TEXT NOT NULL,
      status TEXT NOT NULL,
      notes TEXT,
      createdAt TEXT,
      lastUpdated TEXT
    )
    ''');
  }

  Future<void> close() async {
    final db = await instance.database;
    db.close();
  }
} 