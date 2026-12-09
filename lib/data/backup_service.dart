import 'dart:convert';
import 'dart:io';

import 'package:intl/intl.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../data/database.dart';

class BackupFile {
  const BackupFile({
    required this.path,
    required this.createdAt,
    required this.size,
  });

  final String path;
  final DateTime createdAt;
  final int size;

  String get name => p.basename(path);
}

class BackupService {
  BackupService(this._database);

  final AppDatabase _database;

  static const String format = 'studiq-backup';
  static const String formatVersion = '1';

  Future<Directory> _backupDirectory() async {
    final documents = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(documents.path, 'STUDIQ', 'Backups'));
    if (!await dir.exists()) {
      await dir.create(recursive: true);
    }
    return dir;
  }

  Future<Map<String, dynamic>> buildPayload() async {
    final data = <String, List<Map<String, Object?>>>{};
    for (final table in AppDatabase.dataTables) {
      data[table] = await _database.db.query(table);
    }
    return {
      'format': format,
      'formatVersion': formatVersion,
      'schemaVersion': AppDatabase.version,
      'app': 'STUDIQ',
      'exportedAt': DateTime.now().toIso8601String(),
      'data': data,
    };
  }

  Future<BackupFile> createBackup({bool saveFile = true}) async {
    final payload = await buildPayload();
    final dir = await _backupDirectory();
    final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
    final file = File(p.join(dir.path, 'studiq-backup-$stamp.json'));
    final encoder = const JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(payload));
    final stat = await file.stat();
    return BackupFile(
      path: file.path,
      createdAt: stat.modified,
      size: stat.size,
    );
  }

  Future<BackupFile> writePayloadToFile(Map<String, dynamic> payload) async {
    final dir = await _backupDirectory();
    final stamp = DateFormat('yyyyMMdd-HHmmss').format(DateTime.now());
    final file = File(p.join(dir.path, 'studiq-backup-$stamp.json'));
    final encoder = const JsonEncoder.withIndent('  ');
    await file.writeAsString(encoder.convert(payload));
    final stat = await file.stat();
    return BackupFile(
      path: file.path,
      createdAt: stat.modified,
      size: stat.size,
    );
  }

  Future<List<BackupFile>> listBackups() async {
    final dir = await _backupDirectory();
    final files = await dir
        .list()
        .where(
          (e) =>
              e is File &&
              p.basename(e.path).startsWith('studiq-backup-') &&
              e.path.endsWith('.json'),
        )
        .cast<File>()
        .toList();
    final result = <BackupFile>[];
    for (final file in files) {
      final stat = await file.stat();
      result.add(
        BackupFile(path: file.path, createdAt: stat.modified, size: stat.size),
      );
    }
    result.sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return result;
  }

  Future<void> deleteBackup(BackupFile backup) async {
    final file = File(backup.path);
    if (await file.exists()) await file.delete();
  }

  Map<String, dynamic> parse(String text) {
    final dynamic decoded;
    try {
      decoded = jsonDecode(text);
    } catch (_) {
      throw const BackupException('That file is not valid JSON.');
    }
    if (decoded is! Map<String, dynamic>) {
      throw const BackupException('The backup file has an unexpected shape.');
    }
    if (decoded['format'] != format) {
      throw const BackupException('This file was not created by STUDIQ.');
    }
    final schemaVersion = (decoded['schemaVersion'] as num?)?.toInt() ?? 0;
    if (schemaVersion > AppDatabase.version) {
      throw const BackupException(
        'This backup came from a newer version of STUDIQ.',
      );
    }
    final data = decoded['data'];
    if (data is! Map<String, dynamic>) {
      throw const BackupException('The backup is missing its data section.');
    }
    return decoded;
  }

  Future<void> restore(String text) async {
    final payload = parse(text);
    final data = payload['data'] as Map<String, dynamic>;

    await _database.db.transaction((txn) async {
      final deleteOrder = [
        'questions',
        'quiz_results',
        'assessments',
        'assignments',
        'examinations',
        'schedules',
        'notes',
        'study_sessions',
        'reviewers',
        'reminders',
        'subjects',
        'settings',
      ];
      for (final table in deleteOrder) {
        await txn.delete(table);
      }

      for (final table in AppDatabase.dataTables) {
        final rows = data[table];
        if (rows is! List) continue;
        for (final row in rows) {
          if (row is! Map) continue;
          await txn.insert(
            table,
            row.map((key, value) => MapEntry(key.toString(), value)),
          );
        }
      }
    });
  }
}

class BackupException implements Exception {
  const BackupException(this.message);

  final String message;

  @override
  String toString() => message;
}
