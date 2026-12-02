import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/material.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'core/theme/app_theme.dart';
import 'core/widgets/ambient_glass_backdrop.dart';
import 'data/local/database_helper.dart';
import 'data/repositories/sqlite_diary_repository.dart';
import 'data/services/app_preferences_service.dart';
import 'data/services/backup_service.dart';
import 'data/services/daily_reminder_service.dart';
import 'data/services/media_vault_service.dart';
import 'features/home/home_screen.dart';
import 'features/media/siri_voice_recorder_sheet.dart';
import 'features/splash/shab_negar_splash_screen.dart';
import 'l10n/app_localizations.dart';

class DiaryBouncingScrollBehavior extends MaterialScrollBehavior {
  const DiaryBouncingScrollBehavior();

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics();
  }
}

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();

  final prefsService = AppPreferencesService();
  await prefsService.load();

  final dbHelper = DatabaseHelper();
  final repository = SqliteDiaryRepository(dbHelper);
  final vaultService = MediaVaultService(dbHelper, repository);
  final backupService = BackupService(dbHelper);
  final reminderService = DailyReminderService(repository, prefsService);

// Warm up all shaders (Liquid Glass, Mood Atmosphere, Siri Orb), SQLite,
// and notifications concurrently while the animated splash screen plays.
  final bootFuture = Future.wait<void>([
    LiquidGlassWidgets.initialize().catchError((_) {}),
    AmbientGlassBackdrop.preload().catchError((_) {}),
    SiriVoiceRecorderSheet.preload().catchError((_) {}),
    dbHelper.database.then((_) {}).catchError((_) {}),
    reminderService.initialize().catchError((_) {}),
  ]);

  runApp(
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: LocalDiaryApp(
        prefsService: prefsService,
        repository: repository,
        vaultService: vaultService,
        backupService: backupService,
        reminderService: reminderService,
        bootFuture: bootFuture,
      ),
    ),
  );
}

class LocalDiaryApp extends StatefulWidget {
  final AppPreferencesService prefsService;
  final SqliteDiaryRepository repository;
  final MediaVaultService vaultService;
  final BackupService backupService;
  final DailyReminderService reminderService;
  final Future<void> bootFuture;

  const LocalDiaryApp({
    super.key,
    required this.prefsService,
    required this.repository,
    required this.vaultService,
    required this.backupService,
    required this.reminderService,
    required this.bootFuture,
  });

  @override
  State<LocalDiaryApp> createState() => _LocalDiaryAppState();
}

class _LocalDiaryAppState extends State<LocalDiaryApp>
    with WidgetsBindingObserver {
  late Locale _locale;

  @override
  void initState() {
    super.initState();
    _locale = widget.prefsService.locale;
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.reminderService.syncDailyReminder();
    }
  }

  Future<void> _toggleLocale() async {
    final next =
        _locale.languageCode == 'fa' ? const Locale('en') : const Locale('fa');
    setState(() => _locale = next);
    await widget.prefsService.setLocale(next);
    await widget.reminderService.syncDailyReminder();
  }

  @override
  Widget build(BuildContext context) {
    return ThemeProvider(
      initTheme: AppTheme.build(widget.prefsService.brightness),
      duration: const Duration(milliseconds: 420),
      builder: (context, activeTheme) {
        return MaterialApp(
          debugShowCheckedModeBanner: false,
          scrollBehavior: const DiaryBouncingScrollBehavior(),
          theme: activeTheme,
          locale: _locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            quill.FlutterQuillLocalizations.delegate,
          ],
          home: ShabNegarSplashScreen(
            initializationFuture: widget.bootFuture,
            homeScreen: HomeScreen(
              key: const ValueKey('shab_negar_home'),
              prefsService: widget.prefsService,
              repository: widget.repository,
              vaultService: widget.vaultService,
              backupService: widget.backupService,
              reminderService: widget.reminderService,
              onToggleLocale: _toggleLocale,
            ),
          ),
        );
      },
    );
  }
}
