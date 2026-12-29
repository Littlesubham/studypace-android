import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'models/study_models.dart';
import 'screens/home_screen.dart';
import 'screens/timeline_screen.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const StudyPaceApp());
}

class StudyPaceApp extends StatelessWidget {
  const StudyPaceApp({super.key});

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0F766E);
    return MaterialApp(
      title: 'StudyPace',
      debugShowCheckedModeBanner: false,
      themeMode: ThemeMode.system,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark),
      ),
      home: const _StudyPaceRoot(),
    );
  }
}

class _StudyPaceRoot extends StatefulWidget {
  const _StudyPaceRoot();

  @override
  State<_StudyPaceRoot> createState() => _StudyPaceRootState();
}

class _StudyPaceRootState extends State<_StudyPaceRoot> {
  static const _activeKey = 'studypace_android_active';
  static const _savedKey = 'studypace_android_saved';

  StudyPlan _plan = StudyPlan(
    id: 'plan_${DateTime.now().millisecondsSinceEpoch}',
    bookTitle: '',
    chapters: [],
  );
  List<StudyPlan> _saved = [];
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _loadStorage();
  }

  Future<void> _loadStorage() async {
    final prefs = await SharedPreferences.getInstance();
    final activeRaw = prefs.getString(_activeKey);
    final savedRaw = prefs.getString(_savedKey);
    if (activeRaw != null) {
      try {
        _plan = StudyPlan.fromJson(jsonDecode(activeRaw) as Map<String, dynamic>);
      } catch (_) {}
    }
    if (savedRaw != null) {
      try {
        final list = jsonDecode(savedRaw) as List<dynamic>;
        _saved = list.map((e) => StudyPlan.fromJson(e as Map<String, dynamic>)).toList();
      } catch (_) {}
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _persistActive() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_activeKey, _plan.toJsonString());
  }

  Future<void> _persistSaved() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_savedKey, jsonEncode(_saved.map((p) => p.toJson()).toList()));
  }

  void _saveCurrentPlan() {
    setState(() {
      _plan.savedAt = DateTime.now();
      final idx = _saved.indexWhere((p) => p.id == _plan.id);
      if (idx >= 0) {
        _saved[idx] = _plan.copy();
      } else {
        _saved.insert(0, _plan.copy());
      }
    });
    _persistSaved();
    _persistActive();
  }

  void _openTimeline() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TimelineScreen(
          plan: _plan,
          onPlanChanged: _persistActive,
          onSavePlan: _saveCurrentPlan,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_loaded) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }
    return HomeScreen(
      plan: _plan,
      savedPlans: _saved,
      onPlanChanged: () {
        setState(() {});
        _persistActive();
      },
      onOpenTimeline: _openTimeline,
      onLoadSaved: (loaded) {
        setState(() => _plan = loaded);
        _persistActive();
        _openTimeline();
      },
      onDeleteSaved: (id) {
        setState(() => _saved.removeWhere((p) => p.id == id));
        _persistSaved();
      },
    );
  }
}
