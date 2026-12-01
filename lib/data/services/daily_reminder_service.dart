import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../../core/utils/jalali_calendar_helper.dart';
import '../../domain/repositories/i_diary_repository.dart';
import '../../l10n/app_localizations.dart';
import 'app_preferences_service.dart';

/// Schedules a 22:00 (10 PM) rolling daily reminder that automatically skips
/// today whenever an entry has already been written for today.
class DailyReminderService {
  static const int _baseNotificationId = 2200;
  static const int _rollingDays = 14;
  static const int _reminderHour = 22;
  static const int _reminderMinute = 0;
  static const String _channelId = 'shab_negar_daily_reminder';
  static const String _todayPayload = 'today';

  final IDiaryRepository _repository;
  final AppPreferencesService _prefsService;
  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();

  bool _initialized = false;
  bool _pendingOpenToday = false;
  Future<void>? _syncQueue;
  VoidCallback? _onOpenTodayCallback;

  DailyReminderService(this._repository, this._prefsService);

  void attachOpenTodayHandler(VoidCallback handler) {
    _onOpenTodayCallback = handler;
    if (_pendingOpenToday) {
      _pendingOpenToday = false;
      handler();
    }
  }

  void detachOpenTodayHandler() {
    _onOpenTodayCallback = null;
  }

  Future<void> initialize() async {
    if (_initialized) return;

    try {
      _initLocalTimezone();

      const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
      const darwinInit = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );
      const initSettings = InitializationSettings(
        android: androidInit,
        iOS: darwinInit,
        macOS: darwinInit,
      );

      await _plugin.initialize(
        initSettings,
        onDidReceiveNotificationResponse: (response) {
          if (response.payload == _todayPayload) {
            _handleOpenTodayTap();
          }
        },
      );

      final launchDetails = await _plugin.getNotificationAppLaunchDetails();
      if ((launchDetails?.didNotificationLaunchApp ?? false) &&
          launchDetails?.notificationResponse?.payload == _todayPayload) {
        _pendingOpenToday = true;
      }

      await _requestPermissions();
      _initialized = true;
      await syncDailyReminder();
    } catch (_) {
      // Never block app startup if notifications are unavailable on a platform.
    }
  }

  void _handleOpenTodayTap() {
    final cb = _onOpenTodayCallback;
    if (cb != null) {
      cb();
    } else {
      _pendingOpenToday = true;
    }
  }

  void _initLocalTimezone() {
    tz_data.initializeTimeZones();
    final now = DateTime.now();
    final offsetMs = now.timeZoneOffset.inMilliseconds;
    final abbr = now.timeZoneName;

    tz.Location? matched;
    if (offsetMs == 12600000) {
      // Iran Standard Time (+03:30)
      matched = tz.timeZoneDatabase.locations['Asia/Tehran'];
    }
    matched ??=
        tz.timeZoneDatabase.locations.values.cast<tz.Location?>().firstWhere(
              (loc) =>
                  loc != null &&
                  loc.currentTimeZone.offset == offsetMs &&
                  loc.currentTimeZone.abbreviation == abbr,
              orElse: () => null,
            );
    matched ??=
        tz.timeZoneDatabase.locations.values.cast<tz.Location?>().firstWhere(
              (loc) => loc != null && loc.currentTimeZone.offset == offsetMs,
              orElse: () => null,
            );
    if (matched != null) {
      tz.setLocalLocation(matched);
    }
  }

  Future<void> _requestPermissions() async {
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      await android?.requestNotificationsPermission();
    } else if (Platform.isIOS) {
      final ios = _plugin.resolvePlatformSpecificImplementation<
          IOSFlutterLocalNotificationsPlugin>();
      await ios?.requestPermissions(alert: true, badge: true, sound: true);
    } else if (Platform.isMacOS) {
      final mac = _plugin.resolvePlatformSpecificImplementation<
          MacOSFlutterLocalNotificationsPlugin>();
      await mac?.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  /// Re-evaluates today's entry and updates the 14-day 22:00 reminder schedule.
  Future<void> syncDailyReminder() {
    final prev = _syncQueue ?? Future.value();
    final next = prev.then((_) => _performSync()).catchError((_) {});
    _syncQueue = next;
    return next;
  }

  Future<void> _performSync() async {
    if (!_initialized) return;

    final todayKey = DiaryDateKey.todayKey();
    final todayEntry = await _repository.getEntry(todayKey);
    final hasWrittenToday = todayEntry != null && !todayEntry.isBlank;

    final now = DateTime.now();
    final todayReminderTime = DateTime(
      now.year,
      now.month,
      now.day,
      _reminderHour,
      _reminderMinute,
    );

    final shouldScheduleToday =
        !hasWrittenToday && now.isBefore(todayReminderTime);

    final l10n = lookupAppLocalizations(_prefsService.locale);
    final details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        l10n.reminderChannelName,
        channelDescription: l10n.reminderChannelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
      macOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      ),
    );

    AndroidScheduleMode scheduleMode =
        AndroidScheduleMode.inexactAllowWhileIdle;
    if (Platform.isAndroid) {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      final canExact = await android?.canScheduleExactNotifications() ?? false;
      if (canExact) {
        scheduleMode = AndroidScheduleMode.exactAllowWhileIdle;
      }
    }

    // Cancel all rolling slots first so stale or completed-today alarms never fire.
    for (int i = 0; i < _rollingDays; i++) {
      await _plugin.cancel(_baseNotificationId + i);
    }

    final startOffset = shouldScheduleToday ? 0 : 1;
    for (int offset = startOffset; offset < _rollingDays; offset++) {
      final targetDate = DateTime(
        now.year,
        now.month,
        now.day + offset,
        _reminderHour,
        _reminderMinute,
      );

      await _plugin.zonedSchedule(
        _baseNotificationId + offset,
        l10n.reminderNotificationTitle,
        l10n.reminderNotificationBody,
        tz.TZDateTime.from(targetDate, tz.local),
        details,
        androidScheduleMode: scheduleMode,
        payload: _todayPayload,
      );
    }
  }
}
