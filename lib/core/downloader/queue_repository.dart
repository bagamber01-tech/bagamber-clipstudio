import 'dart:io';

import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import '../security/url_validator.dart';
import 'download_models.dart';

/// Persistent SQLite repository for download queue items with crash-safe recovery.
class QueueRepository {
  QueueRepository({Database? testDatabase}) : _db = testDatabase;

  Database? _db;

  static const String _table = 'download_jobs';

  Future<Database> _open() async {
    if (_db != null && _db!.isOpen) return _db!;
    if (Platform.isWindows || Platform.isLinux || Platform.isMacOS) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }
    final dir = await getApplicationSupportDirectory();
    if (!await dir.exists()) await dir.create(recursive: true);
    final dbPath = p.join(dir.path, 'bagamber_queue.db');
    _db = await openDatabase(
      dbPath,
      version: 1,
      onCreate: (db, _) => createSchema(db),
    );
    return _db!;
  }

  static Future<void> createSchema(Database db) async {
    await db.execute('''
      CREATE TABLE $_table (
        id TEXT PRIMARY KEY,
        url TEXT NOT NULL,
        platform TEXT NOT NULL,
        title TEXT NOT NULL,
        format_id TEXT NOT NULL,
        status TEXT NOT NULL,
        created_at_ms INTEGER NOT NULL,
        progress REAL NOT NULL DEFAULT 0,
        output_path TEXT,
        error_message TEXT,
        retry_count INTEGER NOT NULL DEFAULT 0,
        thumbnail_url TEXT,
        duration_sec REAL
      )
    ''');
  }

  Future<List<DownloadJob>> loadAll() async {
    final db = await _open();
    final rows = await db.query(_table, orderBy: 'created_at_ms DESC');
    return rows.map(_fromRow).toList();
  }

  Future<void> upsert(DownloadJob job) async {
    final db = await _open();
    await db.insert(
      _table,
      _toRow(job),
      conflictAlgorithm: ConflictAlgorithm.replace,
    );
  }

  Future<void> upsertAll(Iterable<DownloadJob> jobs) async {
    final db = await _open();
    final batch = db.batch();
    for (final job in jobs) {
      batch.insert(_table, _toRow(job), conflictAlgorithm: ConflictAlgorithm.replace);
    }
    await batch.commit(noResult: true);
  }

  Future<void> deleteById(String id) async {
    final db = await _open();
    await db.delete(_table, where: 'id = ?', whereArgs: <Object>[id]);
  }

  Future<void> deleteByStatuses(Set<DownloadStatus> statuses) async {
    if (statuses.isEmpty) return;
    final db = await _open();
    final placeholders = List<String>.filled(statuses.length, '?').join(',');
    await db.delete(
      _table,
      where: 'status IN ($placeholders)',
      whereArgs: statuses.map((s) => s.name).toList(),
    );
  }

  Future<void> close() async {
    await _db?.close();
    _db = null;
  }

  Map<String, Object?> _toRow(DownloadJob j) => <String, Object?>{
        'id': j.id,
        'url': j.url,
        'platform': j.platform.name,
        'title': j.title,
        'format_id': j.format.id,
        'status': j.status.name,
        'created_at_ms': j.createdAtMs,
        'progress': j.progress,
        'output_path': j.outputPath,
        'error_message': j.errorMessage,
        'retry_count': j.retryCount,
        'thumbnail_url': j.thumbnailUrl,
        'duration_sec': j.durationSec,
      };

  DownloadJob _fromRow(Map<String, Object?> row) {
    final platformName = row['platform'] as String?;
    final formatId = row['format_id'] as String?;
    final statusName = row['status'] as String?;
    return DownloadJob(
      id: (row['id'] as String?) ?? '',
      url: (row['url'] as String?) ?? '',
      platform: MediaPlatform.values.firstWhere(
        (e) => e.name == platformName,
        orElse: () => MediaPlatform.generic,
      ),
      title: (row['title'] as String?) ?? 'Video',
      format: DownloadFormatPreset.values.firstWhere(
        (e) => e.id == formatId,
        orElse: () => DownloadFormatPreset.mp41080,
      ),
      status: DownloadStatus.values.firstWhere(
        (e) => e.name == statusName,
        orElse: () => DownloadStatus.paused,
      ),
      createdAtMs: (row['created_at_ms'] as int?) ?? 0,
      progress: ((row['progress'] as num?) ?? 0).toDouble(),
      outputPath: row['output_path'] as String?,
      errorMessage: row['error_message'] as String?,
      retryCount: (row['retry_count'] as int?) ?? 0,
      thumbnailUrl: row['thumbnail_url'] as String?,
      durationSec: (row['duration_sec'] as num?)?.toDouble(),
    );
  }
}
