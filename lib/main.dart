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
import 'core/theme/diary_palette.dart';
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
  final isDesktop = Platform.isWindows || Platform.isLinux || Platform.isMacOS;

  // Tiny JSON read (~1-2ms) so desktop splash immediately matches saved theme & locale.
  final prefsService = AppPreferencesService();
  await prefsService.load();

  if (isDesktop) {
    runApp(_DesktopBootstrapApp(prefsService: prefsService));
    return;
  }

  FlutterNativeSplash.preserve(widgetsBinding: widgetsBinding);

  final dbHelper = DatabaseHelper();
  final repository = SqliteDiaryRepository(dbHelper);
  final vaultService = MediaVaultService(dbHelper, repository);
  final backupService = BackupService(dbHelper);
  final reminderService = DailyReminderService(repository, prefsService);

  await Future.wait<void>([
    LiquidGlassWidgets.initialize().catchError((_) {}),
    AmbientGlassBackdrop.preload().catchError((_) {}),
    SiriVoiceRecorderSheet.preload().catchError((_) {}),
    ThanosSnapDeletable.preload().catchError((_) {}),
    dbHelper.database.then((_) {}).catchError((_) {}),
    reminderService.initialize().catchError((_) {}),
  ]);

  FlutterNativeSplash.remove();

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
}

class _DesktopBootstrapApp extends StatefulWidget {
  final AppPreferencesService prefsService;

  const _DesktopBootstrapApp({required this.prefsService});

  @override
  State<_DesktopBootstrapApp> createState() => _DesktopBootstrapAppState();
}

class _DesktopBootstrapAppState extends State<_DesktopBootstrapApp> {
  bool _ready = false;
  bool _fadeSplash = false;
  bool _hideSplash = false;

  late final SqliteDiaryRepository _repository;
  late final MediaVaultService _vaultService;
  late final BackupService _backupService;
  late final DailyReminderService _reminderService;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _bootstrap();
    });
  }

  Future<void> _bootstrap() async {
    // Ensure the emblem PNG finishes decoding and visibly paints before heavy init.
    try {
      await precacheImage(
        const AssetImage('assets/images/shab_negar_emblem.png'),
        context,
        size: const Size(116, 116),
      );
    } catch (_) {}
    await Future<void>.delayed(const Duration(milliseconds: 60));
    if (!mounted) return;

    if (Platform.isWindows || Platform.isLinux) {
      sqfliteFfiInit();
      databaseFactory = databaseFactoryFfi;
    }

    final dbHelper = DatabaseHelper();
    _repository = SqliteDiaryRepository(dbHelper);
    _vaultService = MediaVaultService(dbHelper, _repository);
    _backupService = BackupService(dbHelper);
    _reminderService = DailyReminderService(_repository, widget.prefsService);

    await Future.wait<void>([
      LiquidGlassWidgets.initialize().catchError((_) {}),
      dbHelper.database.then((_) {}).catchError((_) {}),
      _reminderService.initialize().catchError((_) {}),
    ]);

    if (!mounted) return;
    setState(() => _ready = true);

    // Wait for HomeScreen's first frame before fading the splash away.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      setState(() => _fadeSplash = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final locale = widget.prefsService.locale;
    final palette = widget.prefsService.brightness == Brightness.light
        ? DiaryPalette.light
        : DiaryPalette.dark;
    final title = lookupAppLocalizations(locale).appTitle;
    final textDirection =
        locale.languageCode == 'fa' ? TextDirection.rtl : TextDirection.ltr;

    return Directionality(
      textDirection: TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (_ready)
            LiquidGlassWidgets.wrap(
              theme: const GlassThemeData.ios27(),
              child: LocalDiaryApp(
                key: const ValueKey('shab_negar_app_root'),
                prefsService: widget.prefsService,
                repository: _repository,
                vaultService: _vaultService,
                backupService: _backupService,
                reminderService: _reminderService,
              ),
            ),
          if (!_hideSplash)
            IgnorePointer(
              ignoring: _fadeSplash,
              child: AnimatedOpacity(
                opacity: _fadeSplash ? 0.0 : 1.0,
                duration: const Duration(milliseconds: 320),
                curve: Curves.easeOutCubic,
                onEnd: () {
                  if (mounted && _fadeSplash) {
                    setState(() => _hideSplash = true);
                  }
                },
                child: _DesktopSplashView(
                  palette: palette,
                  title: title,
                  textDirection: textDirection,
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DesktopSplashView extends StatelessWidget {
  final DiaryPalette palette;
  final String title;
  final TextDirection textDirection;

  const _DesktopSplashView({
    required this.palette,
    required this.title,
    required this.textDirection,
  });

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: palette.background,
      child: Center(
        child: Directionality(
          textDirection: textDirection,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Image.asset(
                'assets/images/shab_negar_emblem.png',
                width: 116,
                height: 116,
                fit: BoxFit.contain,
                gaplessPlayback: true,
                filterQuality: FilterQuality.high,
              ),
              const SizedBox(height: 18),
              Text(
                title,
                style: TextStyle(
                  fontFamily: 'Vazirmatn',
                  color: palette.ink,
                  fontSize: 23,
                  fontWeight: FontWeight.w700,
                  decoration: TextDecoration.none,
                ),
              ),
            ],
          ),
        ),
      ),
    );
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