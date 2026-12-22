import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../services/study_preferences.dart';
import '../data/database.dart';
import '../data/models.dart';
import '../data/repository.dart';
import '../services/content_analysis.dart';
import '../services/document_extractor.dart';
import '../services/notification_service.dart';
import '../services/study_generator.dart';
import 'pomodoro_controller.dart';

GenerationResult _generateInIsolate(String text) =>
    StudyGenerator.generate(text);

class ImportOutcome {
  const ImportOutcome({
    required this.materialId,
    required this.facts,
    required this.items,
  });

  final int materialId;
  final int facts;
  final int items;
}

/// Which activities to keep when a study set is generated from a document.
enum StudySetKind { both, flashcards, quiz }

class AppController extends ChangeNotifier {
  AppController();

  @visibleForTesting
  AppController.forTest({
    required Repository repository,
    required PomodoroController pomodoroController,
    Map<String, String> initialSettings = const {},
  }) {
    repo = repository;
    _pomodoro = pomodoroController;
    settings = Map<String, String>.from(initialSettings);
    initializing = false;
    error = null;
  }

  final NotificationService notifications = NotificationService();
  late Repository repo;
  PomodoroController? _pomodoro;

  PomodoroController get pomodoro => _pomodoro!;

  bool initializing = true;
  String? error;
  int revision = 0;
  Map<String, String> settings = {};

  Future<void> initialize() async {
    initializing = true;
    error = null;
    notifyListeners();

    _pomodoro?.dispose();
    _pomodoro = null;
    try {
      await AppDatabase.instance.open();
      repo = Repository(AppDatabase.instance);
      settings = await repo.loadSettings();
      final controller = PomodoroController(
        repository: repo,
        notifications: notifications,
        onSessionSaved: bump,
        config: PomodoroConfig.fromSettings(settings),
      );
      _pomodoro = controller;
      await controller.restore();
      unawaited(notifications.initialize());
    } catch (e) {
      _pomodoro?.dispose();
      _pomodoro = null;
      error = 'STUDIQ could not open its local database. ($e)';
    }
    initializing = false;
    notifyListeners();
  }

  void bump() {
    revision++;
    notifyListeners();
  }

  String get userName => settings['user_name'] ?? '';
  String? get profileImagePath {
    final value = settings['profile_image_path'];
    return (value == null || value.isEmpty) ? null : value;
  }

  bool get isOnboarded => settings['onboarded'] == '1';

  ThemeMode get themeMode => switch (settings['theme_mode']) {
    'light' => ThemeMode.light,
    'dark' => ThemeMode.dark,
    _ => ThemeMode.system,
  };

  GradeScale get gradeScale {
    final name = settings['scale_name'];
    if (name == null) return GradeScale.philippine;
    final best = double.tryParse(settings['scale_best'] ?? '');
    final worst = double.tryParse(settings['scale_worst'] ?? '');
    final passing = double.tryParse(settings['scale_passing'] ?? '');
    if (best == null || worst == null || passing == null) {
      return GradeScale.philippine;
    }
    return GradeScale(name: name, best: best, worst: worst, passing: passing);
  }

  List<GradeTransmutationRow> get transmutationTable {
    try {
      final raw = settings['grade_transmutation'];
      if (raw == null || raw.isEmpty) return const [];
      final decoded = jsonDecode(raw);
      if (decoded is! List) return const [];
      return decoded
          .whereType<Map>()
          .map((m) => GradeTransmutationRow.fromMap(m.cast<String, Object?>()))
          .toList();
    } catch (_) {
      return const [];
    }
  }

  Future<void> setTransmutationTable(List<GradeTransmutationRow> rows) async {
    rows.sort((a, b) => b.minimumPercentage.compareTo(a.minimumPercentage));
    final json = jsonEncode(rows.map((r) => r.toMap()).toList());
    settings = {...settings, 'grade_transmutation': json};
    await repo.saveSetting('grade_transmutation', json);
    await repo.syncAutoGrades(transmutationTable);
    bump();
  }

  StudyPreferences get studyPreferences =>
      StudyPreferences.parse(settings[StudyPreferences.key]);

  Future<void> setStudyMethods(Set<StudyMethod> methods) =>
      _set(StudyPreferences.key, StudyPreferences.encode(methods));

  Future<void> _set(String key, String value) async {
    settings = {...settings, key: value};
    await repo.saveSetting(key, value);
    bump();
  }

  Future<void> setUserName(String name) => _set('user_name', name.trim());
  Future<void> setProfileImagePath(String? path) async {
    if (path == null) {
      settings = {...settings}..remove('profile_image_path');
      await repo.saveSetting('profile_image_path', '');
      bump();
    } else {
      await _set('profile_image_path', path);
    }
  }

  Future<void> completeOnboarding() => _set('onboarded', '1');
  Future<void> setThemeMode(ThemeMode mode) =>
      _set('theme_mode', switch (mode) {
        ThemeMode.light => 'light',
        ThemeMode.dark => 'dark',
        ThemeMode.system => 'system',
      });

  Future<void> setGradeScale(GradeScale scale) async {
    settings = {
      ...settings,
      'scale_name': scale.name,
      'scale_best': '${scale.best}',
      'scale_worst': '${scale.worst}',
      'scale_passing': '${scale.passing}',
    };
    await repo.saveSetting('scale_name', scale.name);
    await repo.saveSetting('scale_best', '${scale.best}');
    await repo.saveSetting('scale_worst', '${scale.worst}');
    await repo.saveSetting('scale_passing', '${scale.passing}');
    bump();
  }

  Future<void> replayOnboarding() => _set('onboarded', '0');

  bool get reviewRemindersEnabled => settings['review_reminders'] != '0';

  Future<void> setReviewReminders(bool enabled) =>
      _set('review_reminders', enabled ? '1' : '0');

  double get targetGwa {
    final parsed = double.tryParse(settings['target_gwa'] ?? '');
    if (parsed == null || !parsed.isFinite) return 1.5;
    return parsed.clamp(1.0, 5.0);
  }

  Future<void> setTargetGwa(double value) =>
      _set('target_gwa', value.clamp(1.0, 5.0).toStringAsFixed(2));

  Future<void> setPomodoroConfig(PomodoroConfig config) async {
    settings = {
      ...settings,
      'pomo_focus': '${config.focus}',
      'pomo_short': '${config.shortBreak}',
      'pomo_long': '${config.longBreak}',
      'pomo_cycle': '${config.cycle}',
      'pomo_goal': '${config.dailyGoal}',
      'pomo_sound': config.sound ? '1' : '0',
      'pomo_notifications': config.notificationsEnabled ? '1' : '0',
      'pomo_vibration': config.vibration ? '1' : '0',
      'pomo_auto_start': config.autoStart ? '1' : '0',
    };
    await repo.saveSetting('pomo_focus', '${config.focus}');
    await repo.saveSetting('pomo_short', '${config.shortBreak}');
    await repo.saveSetting('pomo_long', '${config.longBreak}');
    await repo.saveSetting('pomo_cycle', '${config.cycle}');
    await repo.saveSetting('pomo_goal', '${config.dailyGoal}');
    await repo.saveSetting('pomo_sound', config.sound ? '1' : '0');
    await repo.saveSetting(
      'pomo_notifications',
      config.notificationsEnabled ? '1' : '0',
    );
    await repo.saveSetting('pomo_vibration', config.vibration ? '1' : '0');
    await repo.saveSetting('pomo_auto_start', config.autoStart ? '1' : '0');
    await pomodoro.updateConfig(config);
    bump();
  }

  Future<ImportOutcome> importMaterial({
    required Uint8List bytes,
    required String fileName,
    StudySetKind kind = StudySetKind.both,
  }) async {
    final ext = p.extension(fileName).replaceAll('.', '').toLowerCase();
    final document = await DocumentExtractor.extract(bytes, ext);
    final generated = await compute(_generateInIsolate, document.text);
    final result = switch (kind) {
      StudySetKind.both => generated,
      StudySetKind.flashcards => GenerationResult(
        facts: generated.facts,
        items: generated.items
            .where((item) => item.type == ItemType.flashcard)
            .toList(),
        headings: generated.headings,
      ),
      StudySetKind.quiz => GenerationResult(
        facts: generated.facts,
        items: generated.items
            .where((item) => item.type != ItemType.flashcard)
            .toList(),
        headings: generated.headings,
      ),
    };
    if (result.isEmpty || (kind != StudySetKind.both && result.items.isEmpty)) {
      throw const ExtractionException(
        'STUDIQ read the document, but could not identify enough reliable '
        'study material to create activities. Try a text-based PDF or DOCX '
        'with complete paragraphs, headings, and lists. Nothing was made up, '
        'so nothing was saved.',
      );
    }
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'materials'));
    await folder.create(recursive: true);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final savedPath = p.join(folder.path, '${stamp}_$fileName');
    String storedPath = '';
    try {
      await File(savedPath).writeAsBytes(bytes, flush: true);
      storedPath = savedPath;
    } catch (_) {}
    final title = p
        .basenameWithoutExtension(fileName)
        .replaceAll(RegExp(r'[_]+'), ' ')
        .trim();
    final id = await repo.insertMaterial(
      StudyMaterial(
        title: title.isEmpty ? 'Untitled reviewer' : title,
        fileName: fileName,
        fileType: ext,
        filePath: storedPath,
        text: document.text,
        pageCount: document.pageCount,
        createdAt: DateTime.now(),
      ),
      result.facts,
      result.items,
    );
    bump();
    return ImportOutcome(
      materialId: id,
      facts: result.facts.length,
      items: result.items.length,
    );
  }

  Future<ImportOutcome?> regenerate(int materialId) async {
    final material = await repo.getMaterial(materialId);
    if (material == null) return null;
    final result = await compute(_generateInIsolate, material.text);
    if (result.isEmpty) return null;
    await repo.replaceGenerated(materialId, result.facts, result.items);
    _forget(materialId);
    bump();
    return ImportOutcome(
      materialId: materialId,
      facts: result.facts.length,
      items: result.items.length,
    );
  }

  final Map<int, Future<QuestionBank>> _banks = {};
  final Map<int, Future<ContentAnalysis>> _analyses = {};

  Future<QuestionBank> questionBank(int materialId) =>
      _cached(_banks, materialId, () async {
        final material = await repo.getMaterial(materialId);
        if (material == null) return const QuestionBank([], {});
        return compute(StudyGenerator.bank, material.text);
      });

  Future<ContentAnalysis> analysisFor(int materialId, String text) => _cached(
    _analyses,
    materialId,
    () => compute(ContentAnalyzer.analyze, text),
  );

  Future<T> _cached<T>(
    Map<int, Future<T>> cache,
    int key,
    Future<T> Function() create,
  ) async {
    final future = cache.remove(key) ?? create();
    cache[key] = future;
    if (cache.length > 2) cache.remove(cache.keys.first);
    try {
      return await future;
    } catch (_) {
      cache.remove(key);
      rethrow;
    }
  }

  void _forget([int? materialId]) {
    if (materialId == null) {
      _banks.clear();
      _analyses.clear();
    } else {
      _banks.remove(materialId);
      _analyses.remove(materialId);
    }
  }

  Future<void> deleteMaterial(int id) async {
    await repo.deleteMaterial(id);
    _forget(id);
    bump();
  }

  Future<void> renameMaterial(int id, String title) async {
    await repo.renameMaterial(id, title);
    bump();
  }

  Future<void> resetProgress(int id) async {
    await repo.resetProgress(id);
    bump();
  }

  Future<void> backupDatabase(String destinationPath) =>
      AppDatabase.instance.backupTo(destinationPath);

  Future<Uint8List> exportDatabaseBytes() => AppDatabase.instance.exportBytes();

  Future<void> restoreDatabase(Uint8List bytes) async {
    await AppDatabase.instance.restoreFrom(bytes);
    _forget();
    repo = Repository(AppDatabase.instance);
    settings = await repo.loadSettings();
    final controller = PomodoroController(
      repository: repo,
      notifications: notifications,
      onSessionSaved: bump,
      config: PomodoroConfig.fromSettings(settings),
    );
    _pomodoro?.dispose();
    _pomodoro = controller;
    await controller.restore();
    bump();
  }

  Future<void> eraseEverything() async {
    await repo.clearUserData();
    _forget();
    settings = {...settings}..remove('pomo_state');
    pomodoro.resetAll();
    bump();
  }

  @override
  void dispose() {
    _pomodoro?.dispose();
    _pomodoro = null;
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({
    super.key,
    required AppController controller,
    required super.child,
  }) : super(notifier: controller);

  static AppController of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<AppScope>();
    assert(scope != null, 'AppScope not found in widget tree');
    return scope!.notifier!;
  }

  static AppController read(BuildContext context) {
    final element = context.getElementForInheritedWidgetOfExactType<AppScope>();
    return (element!.widget as AppScope).notifier!;
  }
}
