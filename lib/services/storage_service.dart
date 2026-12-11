import 'dart:convert';
import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:path_provider/path_provider.dart';
import '../config/constants.dart';
import '../models/analysis_record.dart';
import '../models/ai_report.dart';

class StorageService {
  final Future<Directory> Function() directoryProvider;
  final String? ownerId;
  StorageService({
    Future<Directory> Function()? directoryProvider,
    this.ownerId,
  }) : directoryProvider =
           directoryProvider ?? getApplicationDocumentsDirectory;
  List<AnalysisRecord> _records = [];
  Directory? _directory;
  Future<void>? _initialization;
  Future<void> _operations = Future<void>.value();
  Future<void> _mutate(Future<void> Function() action) {
    final next = _operations.then((_) => action());
    _operations = next.catchError((Object _) {});
    return next;
  }

  Future<void> initialize() =>
      _initialization ??= _load().catchError((Object error) {
        _initialization = null;
        throw error;
      });
  Future<void> _load() async {
    final relativePath = ownerId == null
        ? 'uvilla_history'
        : 'uvilla_history/users/${sha256.convert(utf8.encode(ownerId!))}';
    _directory = Directory('${(await directoryProvider()).path}/$relativePath');
    await _directory!.create(recursive: true);
    final file = File('${_directory!.path}/records.json');
    if (await file.exists()) {
      final data = jsonDecode(await file.readAsString()) as List;
      _records = data
          .map(
            (r) => AnalysisRecord.fromMap(Map<String, dynamic>.from(r as Map)),
          )
          .toList();
    }
  }

  Future<void> _write(List<AnalysisRecord> records) async {
    final tmp = File('${_directory!.path}/records.json.tmp');
    await tmp.writeAsString(
      jsonEncode(records.map((r) => r.toMap()).toList()),
      flush: true,
    );
    await tmp.rename('${_directory!.path}/records.json');
    _records = records;
  }

  Future<void> saveRecord(AnalysisRecord record) => _mutate(() async {
    await initialize();
    await _write([record, ..._records.where((r) => r.id != record.id)]);
  });

  Future<void> saveReport(String id, AiReport report) => _mutate(() async {
    await initialize();
    if (!_records.any((r) => r.id == id)) return;
    await _write(
      _records.map((r) => r.id == id ? r.withReport(report) : r).toList(),
    );
  });

  Future<List<AnalysisRecord>> getAllRecords() async {
    await initialize();
    await _operations;
    return List.of(_records)..sort((a, b) => b.date.compareTo(a.date));
  }

  Future<List<AnalysisRecord>> getRecordsBySampleType(SampleType type) async =>
      (await getAllRecords()).where((r) => r.sampleType == type).toList();
  Future<AnalysisRecord?> getRecord(String id) async {
    final list = (await getAllRecords()).where((r) => r.id == id);
    return list.isEmpty ? null : list.first;
  }

  Future<int> getRecordCount() async => (await getAllRecords()).length;
  Future<void> deleteRecord(String id) => _mutate(() async {
    await initialize();
    await _write(_records.where((r) => r.id != id).toList());
  });

  Future<void> deleteAllRecords() => _mutate(() async {
    await initialize();
    await _write([]);
  });

  Future<void> close() async {}
}
