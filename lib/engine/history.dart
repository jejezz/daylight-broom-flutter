import 'dart:io';

import '../rules/rule_store.dart';
import '../storage/json_file.dart';

/// [move]·[trash]는 규칙 정리, [junk]는 정크 정리(영구 삭제), [uninstall]은 앱 제거(휴지통),
/// [duplicates]는 중복 파일 정리(휴지통).
enum HistoryKind {
  move,
  trash,
  junk,
  uninstall,
  duplicates;

  /// 규칙 정리 기록 (자동 정리 화면).
  static const tidy = {move, trash};

  /// 정크 정리·앱 제거 기록 (개요 화면).
  static const cleanup = {junk, uninstall};

  /// 중복 파일 정리 기록 (중복 파일 화면).
  static const duplicate = {duplicates};
}

/// 정리한 파일 하나의 기록. 되돌리기에 필요한 경로를 함께 남긴다.
class HistoryEntry {
  const HistoryEntry({
    required this.id,
    required this.time,
    required this.ruleId,
    required this.ruleName,
    required this.kind,
    required this.fileName,
    required this.sourcePath,
    this.resultPath,
    this.error,
    this.restoredPath,
    this.bytes,
    this.count,
    this.hidden = false,
  });

  final String id;
  final DateTime time;
  final String ruleId;
  final String ruleName;
  final HistoryKind kind;
  final String fileName;
  final String sourcePath;

  /// 옮긴 곳, 또는 휴지통 안의 위치. 휴지통 위치를 알 수 없으면 null (Windows).
  final String? resultPath;
  final String? error;

  /// 되돌렸다면 되돌려진 위치.
  final String? restoredPath;

  /// 정크 정리·앱 제거가 다룬 용량과 항목 수 (규칙 정리 기록에는 없다).
  final int? bytes;
  final int? count;

  /// 사용자가 기록을 지웠지만, 되돌려 놓은 파일을 재시작 뒤에도 규칙이 다시 옮기지 않게
  /// 남겨 둔 항목. 화면에는 보이지 않는다 ([TidyService.clearHistory]).
  final bool hidden;

  bool get succeeded => error == null;
  bool get undone => restoredPath != null;
  bool get canUndo => succeeded && !undone && resultPath != null;

  HistoryEntry withRestored(String path) => _copy(restoredPath: path);

  HistoryEntry asHidden() => _copy(hidden: true);

  HistoryEntry _copy({String? restoredPath, bool? hidden}) => HistoryEntry(
        id: id,
        time: time,
        ruleId: ruleId,
        ruleName: ruleName,
        kind: kind,
        fileName: fileName,
        sourcePath: sourcePath,
        resultPath: resultPath,
        error: error,
        restoredPath: restoredPath ?? this.restoredPath,
        bytes: bytes,
        count: count,
        hidden: hidden ?? this.hidden,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'time': time.toIso8601String(),
        'ruleId': ruleId,
        'ruleName': ruleName,
        'kind': kind.name,
        'fileName': fileName,
        'sourcePath': sourcePath,
        if (resultPath != null) 'resultPath': resultPath,
        if (error != null) 'error': error,
        if (restoredPath != null) 'restoredPath': restoredPath,
        if (bytes != null) 'bytes': bytes,
        if (count != null) 'count': count,
        if (hidden) 'hidden': true,
      };

  factory HistoryEntry.fromJson(Map<String, Object?> json) => HistoryEntry(
        id: json['id'] as String,
        time: DateTime.parse(json['time'] as String),
        ruleId: json['ruleId'] as String,
        ruleName: json['ruleName'] as String,
        kind: HistoryKind.values.byName(json['kind'] as String),
        fileName: json['fileName'] as String,
        sourcePath: json['sourcePath'] as String,
        resultPath: json['resultPath'] as String?,
        error: json['error'] as String?,
        restoredPath: json['restoredPath'] as String?,
        bytes: json['bytes'] as int?,
        count: json['count'] as int?,
        hidden: json['hidden'] as bool? ?? false,
      );
}

/// 기록을 `history.json`에 저장한다. 최근 [maxEntries]개만 남긴다.
class HistoryStore {
  HistoryStore(Directory directory) : _file = JsonFile(directory, fileName);

  factory HistoryStore.standard() => HistoryStore(Directory(RuleStore.appSupportPath()));

  static const fileName = 'history.json';
  static const maxEntries = 500;

  final JsonFile _file;

  /// 최신 항목이 앞에 오는 목록.
  Future<List<HistoryEntry>> load() async {
    final json = await _file.read();
    if (json == null) return [];
    try {
      return [for (final e in (json['entries'] as List)) HistoryEntry.fromJson((e as Map).cast<String, Object?>())];
    } on Object {
      await _file.quarantine();
      return [];
    }
  }

  Future<void> save(List<HistoryEntry> entries) => _file.write({
        'version': 1,
        'entries': [for (final e in entries.take(maxEntries)) e.toJson()],
      });
}
