import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../data/database.dart';
import '../data/models.dart';
import '../data/repository.dart';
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

class AppController extends ChangeNotifier {
  AppController();

  final NotificationService notifications = NotificationService();
  late Repository repo;
  late PomodoroController pomodoro;

  bool initializing = true;
  String? error;
  int revision = 0;
  Map<String, String> settings = {};

  Future<void> initialize() async {
    initializing = true;
    error = null;
    notifyListeners();
    try {
      await AppDatabase.instance.open();
      repo = Repository(AppDatabase.instance);
      settings = await repo.loadSettings();
      pomodoro = PomodoroController(
        repository: repo,
        notifications: notifications,
        onSessionSaved: bump,
        config: PomodoroConfig.fromSettings(settings),
      );
      await pomodoro.restore();
      unawaited(notifications.initialize());
    } catch (e) {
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
  String? get profileImagePath => settings['profile_image_path'];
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
  Future<void> setThemeMode(ThemeMode mode) => _set(
    'theme_mode',
    switch (mode) {
      ThemeMode.light => 'light',
      ThemeMode.dark => 'dark',
      ThemeMode.system => 'system',
    },
  );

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

  Future<void> setPomodoroConfig(PomodoroConfig config) async {
    settings = {
      ...settings,
      'pomo_focus': '${config.focus}',
      'pomo_short': '${config.shortBreak}',
      'pomo_long': '${config.longBreak}',
      'pomo_cycle': '${config.cycle}',
      'pomo_goal': '${config.dailyGoal}',
    };
    await repo.saveSetting('pomo_focus', '${config.focus}');
    await repo.saveSetting('pomo_short', '${config.shortBreak}');
    await repo.saveSetting('pomo_long', '${config.longBreak}');
    await repo.saveSetting('pomo_cycle', '${config.cycle}');
    await repo.saveSetting('pomo_goal', '${config.dailyGoal}');
    await pomodoro.updateConfig(config);
    bump();
  }

  Future<ImportOutcome> importMaterial({
    required String path,
    required String fileName,
  }) async {
    final file = File(path);
    final bytes = await file.readAsBytes();
    final ext = p.extension(fileName).replaceAll('.', '').toLowerCase();
    final document = await DocumentExtractor.extract(bytes, ext);
    final result = await compute(_generateInIsolate, document.text);
    if (result.isEmpty) {
      throw const ExtractionException(
        'STUDIQ read the document, but could not identify enough reliable '
        'study material to create activities. Try a text-based PDF or DOCX '
        with complete paragraphs, headings, and lists. Nothing was made up, '
        so nothing was saved.',
      );
    }
    final dir = await getApplicationDocumentsDirectory();
    final folder = Directory(p.join(dir.path, 'materials'));
    await folder.create(recursive: true);
    final stamp = DateTime.now().millisecondsSinceEpoch;
    final savedPath = p.join(folder.path, '${stamp}_$fileName');
    String storedPath = '';
    try {
      await file.copy(savedPath);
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
    bump();
    return ImportOutcome(
      materialId: materialId,
      facts: result.facts.length,
      items: result.items.length,
    );
  }

  Future<void> deleteMaterial(int id) async {
    await repo.deleteMaterial(id);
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

  Future<void> eraseEverything() async {
    pomodoro.reset();
    await repo.clearAll();
    settings = {};
    pomodoro.updateConfig(const PomodoroConfig());
    bump();
  }

  @override
  void dispose() {
    if (!initializing && error == null) pomodoro.dispose();
    super.dispose();
  }
}

class AppScope extends InheritedNotifier<AppController> {
  const AppScope({super.key, required AppController controller, required super.child})
    : super(notifier: controller);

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
