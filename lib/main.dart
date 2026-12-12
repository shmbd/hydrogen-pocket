import 'package:material_ui/material_ui.dart';

import 'models/gemini_models.dart';
import 'screens/chat_screen.dart';
import 'services/gemini_api.dart';
import 'services/storage_service.dart';
import 'theme/app_theme.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(HydrogenPocketApp());
}

class HydrogenPocketApp extends StatefulWidget {
  final StorageService storage;
  final GeminiApiService api;
  final AppSettings? initialSettings;

  HydrogenPocketApp({
    super.key,
    StorageService? storage,
    GeminiApiService? api,
    this.initialSettings,
  })  : storage = storage ?? StorageService(),
        api = api ?? GeminiApiService();

  @override
  State<HydrogenPocketApp> createState() => _HydrogenPocketAppState();
}

class _HydrogenPocketAppState extends State<HydrogenPocketApp> {
  late AppSettings _settings;

  @override
  void initState() {
    super.initState();
    _settings = widget.initialSettings ?? const AppSettings();
    if (widget.initialSettings == null) {
      _loadSettings();
    }
  }

  Future<void> _loadSettings() async {
    final loaded = await widget.storage.loadSettings();
    if (!mounted) return;
    setState(() => _settings = loaded);
  }

  Future<void> _updateSettings(AppSettings updated) async {
    setState(() => _settings = updated);
    await widget.storage.saveSettings(updated);
  }

  ThemeMode _resolveThemeMode(String mode) {
    switch (mode) {
      case 'light':
        return ThemeMode.light;
      case 'dark':
      case 'amoled':
        return ThemeMode.dark;
      default:
        return ThemeMode.system;
    }
  }

  @override
  Widget build(BuildContext context) {
    final darkTheme = _settings.themeMode == 'amoled'
        ? AppTheme.amoled()
        : AppTheme.dark();

    return MaterialApp(
      title: 'Hydrogen Pocket',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: darkTheme,
      themeMode: _resolveThemeMode(_settings.themeMode),
      home: ChatScreen(
        storage: widget.storage,
        api: widget.api,
        settings: _settings,
        onUpdateSettings: _updateSettings,
      ),
    );
  }
}
