import 'dart:async' show unawaited;
import 'dart:io' show Platform;
import 'package:animated_theme_switcher/animated_theme_switcher.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart'
    show HardwareKeyboard, KeyDownEvent, KeyEvent, LogicalKeyboardKey;
import 'package:flutter_native_splash/flutter_native_splash.dart';
import 'package:flutter_quill/flutter_quill.dart' as quill;
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import 'package:sqflite_common_ffi/sqflite_ffi.dart';

import 'core/theme/app_theme.dart';
import 'core/utils/desktop_media_helper.dart';
import 'core/widgets/ambient_glass_backdrop.dart';
import 'core/widgets/thanos_snap_deletable.dart';
import 'data/local/database_helper.dart';
import 'data/repositories/sqlite_diary_repository.dart';
import 'data/services/app_preferences_service.dart';
import 'data/services/backup_service.dart';
import 'data/services/daily_reminder_service.dart';
import 'data/services/media_vault_service.dart';
import 'features/home/home_screen.dart';
import 'features/media/siri_voice_recorder_sheet.dart';
import 'l10n/app_localizations.dart';

class DiaryBouncingScrollBehavior extends MaterialScrollBehavior {
  const DiaryBouncingScrollBehavior();

  @override
  Set<PointerDeviceKind> get dragDevices => const {
    PointerDeviceKind.touch,
    PointerDeviceKind.mouse,
    PointerDeviceKind.trackpad,
    PointerDeviceKind.stylus,
    PointerDeviceKind.unknown,
  };

  @override
  ScrollPhysics getScrollPhysics(BuildContext context) {
    return const BouncingScrollPhysics();
  }
}

Future<void> main() async {
  final widgetsBinding = WidgetsFlutterBinding.ensureInitialized();
  final isMobile = Platform.isAndroid || Platform.isIOS;
  final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  if (isMobile) {
    FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);
  }

  // Only SQLite FFI is needed before first frame on desktop.
  // libmpv (just_audio / video_player) is deferred until after the window shows.
  if (Platform.isWindows || Platform.isLinux) {
    sqfliteFfiInit();
    databaseFactory = databaseFactoryFfi;
  }

  final prefsService = AppPreferencesService();
  await prefsService.load();

  final dbHelper = DatabaseHelper();
  final repository = SqliteDiaryRepository(dbHelper);
  final vaultService = MediaVaultService(dbHelper, repository);
  final backupService = BackupService(dbHelper);
  final reminderService = DailyReminderService(repository, prefsService);

  if (isDesktop) {
    // Keep desktop startup ultra-fast: only initialize essentials before showing window.
    await Future.wait<void>([
      LiquidGlassWidgets.initialize().catchError((_) {}),
      dbHelper.database.then((_) {}).catchError((_) {}),
      reminderService.initialize().catchError((_) {}),
    ]);
  } else {
    await Future.wait<void>([
      LiquidGlassWidgets.initialize().catchError((_) {}),
      AmbientGlassBackdrop.preload().catchError((_) {}),
      SiriVoiceRecorderSheet.preload().catchError((_) {}),
      ThanosSnapDeletable.preload().catchError((_) {}),
      dbHelper.database.then((_) {}).catchError((_) {}),
      reminderService.initialize().catchError((_) {}),
    ]);
    FlutterNativeSplash.remove();
  }

  runApp(
    LiquidGlassWidgets.wrap(
      theme: const GlassThemeData.ios27(),
      child: LocalDiaryApp(
        prefsService: prefsService,
        repository: repository,
        vaultService: vaultService,
        backupService: backupService,
        reminderService: reminderService,
      ),
    ),
  );

  // Warm up shaders & libmpv silently after the first frame is already visible.
  if (isDesktop) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(AmbientGlassBackdrop.preload().catchError((_) {}));
      unawaited(ThanosSnapDeletable.preload().catchError((_) {}));
      unawaited(
        Future<void>.delayed(const Duration(milliseconds: 1200), () {
          DesktopMediaHelper.ensureInitialized();
        }),
      );
    });
  }
}

class LocalDiaryApp extends StatefulWidget {
  final AppPreferencesService prefsService;
  final SqliteDiaryRepository repository;
  final MediaVaultService vaultService;
  final BackupService backupService;
  final DailyReminderService reminderService;

  const LocalDiaryApp({
    super.key,
    required this.prefsService,
    required this.repository,
    required this.vaultService,
    required this.backupService,
    required this.reminderService,
  });

  @override
  State<LocalDiaryApp> createState() => _LocalDiaryAppState();
}

class _LocalDiaryAppState extends State<LocalDiaryApp>
    with WidgetsBindingObserver {
  final GlobalKey<NavigatorState> _navigatorKey = GlobalKey<NavigatorState>();
  late Locale _locale;

  @override
  void initState() {
    super.initState();
    _locale = widget.prefsService.locale;
    WidgetsBinding.instance.addObserver(this);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return false;
    }
    final nav = _navigatorKey.currentState;
    if (nav == null || !nav.canPop()) return false;
    nav.maybePop();
    return true;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      widget.reminderService.syncDailyReminder();
    }
  }

  Future<void> _toggleLocale() async {
    final next = _locale.languageCode == 'fa'
        ? const Locale('en')
        : const Locale('fa');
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
          navigatorKey: _navigatorKey,
          debugShowCheckedModeBanner: false,
          scrollBehavior: const DiaryBouncingScrollBehavior(),
          theme: activeTheme,
          locale: _locale,
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [
            ...AppLocalizations.localizationsDelegates,
            quill.FlutterQuillLocalizations.delegate,
          ],
          home: HomeScreen(
            key: const ValueKey('shab_negar_home'),
            prefsService: widget.prefsService,
            repository: widget.repository,
            vaultService: widget.vaultService,
            backupService: widget.backupService,
            reminderService: widget.reminderService,
            onToggleLocale: _toggleLocale,
          ),
        );
      },
    );
  }
}
