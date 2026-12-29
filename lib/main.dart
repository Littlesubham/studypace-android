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

class StudyPaceApp extends StatefulWidget {
  const StudyPaceApp({super.key});

  @override
  State<StudyPaceApp> createState() => _StudyPaceAppState();
}

class _StudyPaceAppState extends State<StudyPaceApp> {
  static const _activeKey = 'studypace_v3_active';
  static const _savedKey = 'studypace_v3_saved';
  static const _langKey = 'studypace_v3_lang';
  static const _darkKey = 'studypace_v3_dark';
  static const _apiKeyPref = 'studypace_v3_apikey';
  static const _startTimeKey = 'studypace_v3_starttime';

  StudyPlan _plan = StudyPlan(id: 'plan_${DateTime.now().millisecondsSinceEpoch}', bookTitle: '', chapters: []);
  List<StudyPlan> _saved = [];
  String _lang = 'en';
  bool _isDark = false;
  String _apiKey = '';
  TimeOfDay _startTime = const TimeOfDay(hour: 7, minute: 0);
  bool _loaded = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    _lang = p.getString(_langKey) ?? 'en';
    _isDark = p.getBool(_darkKey) ?? false;
    _apiKey = p.getString(_apiKeyPref) ?? '';
    final st = p.getString(_startTimeKey);
    if (st != null && st.contains(':')) {
      final parts = st.split(':');
      _startTime = TimeOfDay(hour: int.tryParse(parts[0]) ?? 7, minute: int.tryParse(parts[1]) ?? 0);
    }
    final activeRaw = p.getString(_activeKey);
    if (activeRaw != null) {
      try { _plan = StudyPlan.fromJson(jsonDecode(activeRaw) as Map<String, dynamic>); } catch (_) {}
    }
    final savedRaw = p.getString(_savedKey);
    if (savedRaw != null) {
      try { _saved = (jsonDecode(savedRaw) as List<dynamic>).map((e) => StudyPlan.fromJson(e as Map<String, dynamic>)).toList(); } catch (_) {}
    }
    if (mounted) setState(() => _loaded = true);
  }

  Future<void> _persistActive() async => (await SharedPreferences.getInstance()).setString(_activeKey, _plan.toJsonString());
  Future<void> _persistSaved() async => (await SharedPreferences.getInstance()).setString(_savedKey, jsonEncode(_saved.map((e) => e.toJson()).toList()));

  Future<void> _toggleLang() async {
    setState(() => _lang = _lang == 'bn' ? 'en' : 'bn');
    (await SharedPreferences.getInstance()).setString(_langKey, _lang);
  }

  Future<void> _toggleTheme() async {
    setState(() => _isDark = !_isDark);
    (await SharedPreferences.getInstance()).setBool(_darkKey, _isDark);
  }

  Future<void> _saveSettings(String key, TimeOfDay time) async {
    setState(() { _apiKey = key; _startTime = time; });
    final p = await SharedPreferences.getInstance();
    await p.setString(_apiKeyPref, key);
    await p.setString(_startTimeKey, '${time.hour}:${time.minute}');
  }

  void _saveCurrentPlan() {
    setState(() {
      _plan.savedAt = DateTime.now();
      final idx = _saved.indexWhere((x) => x.id == _plan.id);
      if (idx >= 0) {
        _saved[idx] = _plan.copy();
      } else {
        _saved.insert(0, _plan.copy());
      }
    });
    _persistSaved();
    _persistActive();
  }

  @override
  Widget build(BuildContext context) {
    const seed = Color(0xFF0F766E);
    return MaterialApp(
      title: 'StudyPace',
      debugShowCheckedModeBanner: false,
      themeMode: _isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.light)),
      darkTheme: ThemeData(useMaterial3: true, colorScheme: ColorScheme.fromSeed(seedColor: seed, brightness: Brightness.dark)),
      home: !_loaded
          ? const Scaffold(body: Center(child: CircularProgressIndicator()))
          : Builder(
              builder: (navCtx) => HomeScreen(
                plan: _plan,
                savedPlans: _saved,
                lang: _lang,
                isDark: _isDark,
                apiKey: _apiKey,
                startTime: _startTime,
                onToggleLang: _toggleLang,
                onToggleTheme: _toggleTheme,
                onSaveSettings: _saveSettings,
                onPlanChanged: () { setState(() {}); _persistActive(); },
                onOpenTimeline: () => Navigator.of(navCtx).push(
                  MaterialPageRoute<void>(
                    builder: (_) => TimelineScreen(
                      plan: _plan,
                      lang: _lang,
                      startTime: _startTime,
                      onPlanChanged: _persistActive,
                      onSavePlan: _saveCurrentPlan,
                    ),
                  ),
                ),
                onLoadSaved: (loaded) {
                  setState(() => _plan = loaded);
                  _persistActive();
                  Navigator.of(navCtx).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TimelineScreen(
                        plan: _plan,
                        lang: _lang,
                        startTime: _startTime,
                        onPlanChanged: _persistActive,
                        onSavePlan: _saveCurrentPlan,
                      ),
                    ),
                  );
                },
                onDeleteSaved: (id) { setState(() => _saved.removeWhere((p) => p.id == id)); _persistSaved(); },
              ),
            ),
    );
  }
}
