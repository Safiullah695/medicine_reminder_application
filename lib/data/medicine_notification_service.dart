import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as timezone_data;
import 'package:timezone/timezone.dart' as timezone;

import '../models/medicine_form_data.dart';
import 'medicine_store.dart';

class MedicineNotificationStatus {
  const MedicineNotificationStatus({
    required this.notificationsEnabled,
    required this.exactAlarmsEnabled,
  });

  final bool notificationsEnabled;
  final bool exactAlarmsEnabled;
}

class MedicineNotificationService {
  MedicineNotificationService._();

  static final instance = MedicineNotificationService._();
  static const _soundUriKey = 'medicine_notification_sound_uri';
  static const _soundTitleKey = 'medicine_notification_sound_title';
  static const _scheduleVersionKey = 'medicine_notification_schedule_version';
  static const _scheduleVersion = 2;
  static const _defaultChannelId = 'medicine_reminders_default_v3';
  static const _ringtoneChannel = MethodChannel(
    'medicine_reminder/notification_sound',
  );
  static const _markTakenAction = 'mark_taken';
  static const _markSkippedAction = 'mark_skipped';
  static const _snoozeFiveAction = 'snooze_5';
  static const _snoozeTenAction = 'snooze_10';

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  final ValueNotifier<int> doseActionRevision = ValueNotifier<int>(0);
  final ValueNotifier<int> notificationOpenRevision = ValueNotifier<int>(0);
  String? lastOpenedReminder;
  bool _initialized = false;
  AndroidScheduleMode _scheduleMode = AndroidScheduleMode.inexactAllowWhileIdle;

  bool get _isAndroid => !kIsWeb && Platform.isAndroid;
  bool get _isIOS => !kIsWeb && Platform.isIOS;
  bool get _isSupported => _isAndroid || _isIOS;

  Future<String> get selectedSoundTitle async {
    final preferences = await SharedPreferences.getInstance();
    return preferences.getString(_soundTitleKey) ??
        'Default notification sound';
  }

  Future<bool> chooseNotificationSound() async {
    if (!_isAndroid) {
      throw UnsupportedError(
        'Choosing a system notification sound is available on Android only.',
      );
    }
    await initialize();

    final preferences = await SharedPreferences.getInstance();
    final currentSoundUri = preferences.getString(_soundUriKey);
    final selection = await _ringtoneChannel.invokeMapMethod<String, Object?>(
      'pickNotificationSound',
      {'existingUri': currentSoundUri},
    );
    if (selection == null) return false;

    final soundUri = selection['uri'];
    final soundTitle = selection['title'];
    if (soundUri is! String || soundTitle is! String) {
      throw const FormatException(
        'The selected notification sound is invalid.',
      );
    }

    final savedUri = await preferences.setString(_soundUriKey, soundUri);
    final savedTitle = await preferences.setString(_soundTitleKey, soundTitle);
    if (!savedUri || !savedTitle) {
      throw StateError('The notification sound could not be saved.');
    }

    final previousChannelId = _channelIdForSound(currentSoundUri);
    final updatedChannelId = _channelIdForSound(soundUri);
    if (previousChannelId != updatedChannelId) {
      final android = _androidPlugin;
      await android.deleteNotificationChannel(channelId: previousChannelId);
    }
    return true;
  }

  Future<void> openNotificationSettings() async {
    if (!_isAndroid) return;
    await _androidPlugin.openAppNotificationSettings();
  }

  Future<void> openExactAlarmSettings() async {
    if (!_isAndroid) return;
    await _androidPlugin.requestExactAlarmsPermission();
  }

  Future<void> initialize() async {
    if (!_isSupported || _initialized) return;

    timezone_data.initializeTimeZones();
    await _updateLocalTimezone();

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('ic_notification'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestBadgePermission: false,
          requestSoundPermission: false,
        ),
      ),
      onDidReceiveNotificationResponse: _receiveNotificationResponse,
    );
    _initialized = true;

    final launchDetails = await _plugin.getNotificationAppLaunchDetails();
    if (launchDetails?.didNotificationLaunchApp == true) {
      final response = launchDetails?.notificationResponse;
      if (response != null) {
        await _handleNotificationResponseSafely(response);
      }
    }
  }

  Future<MedicineNotificationStatus> scheduleMedicines(
    List<MedicineFormData> medicines, {
    bool requestPermissions = false,
  }) async {
    if (!_isSupported) {
      return const MedicineNotificationStatus(
        notificationsEnabled: true,
        exactAlarmsEnabled: true,
      );
    }
    await initialize();
    await _updateLocalTimezone();

    var notificationsEnabled = true;
    var exactAlarmsEnabled = true;

    if (_isAndroid) {
      final android = _androidPlugin;
      if (requestPermissions) {
        notificationsEnabled =
            await android.requestNotificationsPermission() ??
            await android.areNotificationsEnabled() ??
            false;
      } else {
        notificationsEnabled = await android.areNotificationsEnabled() ?? false;
      }

      exactAlarmsEnabled =
          await android.canScheduleExactNotifications() ?? false;
      if (requestPermissions && notificationsEnabled && !exactAlarmsEnabled) {
        await android.requestExactAlarmsPermission();
        exactAlarmsEnabled =
            await android.canScheduleExactNotifications() ?? false;
      }
      _scheduleMode = exactAlarmsEnabled
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    } else if (_isIOS && requestPermissions) {
      notificationsEnabled =
          await _plugin
              .resolvePlatformSpecificImplementation<
                IOSFlutterLocalNotificationsPlugin
              >()
              ?.requestPermissions(alert: true, sound: true) ??
          false;
    }

    final notificationIds = <int, String>{};
    for (final medicine in medicines) {
      if (medicine.id.isEmpty) {
        throw StateError(
          'Medicine "${medicine.name}" has no saved ID and cannot be scheduled.',
        );
      }
      for (final reminderTime in medicine.reminderTimes) {
        final identity =
            '${medicine.id}:${reminderTime.hour}:${reminderTime.minute}';
        final id = notificationIdForMedicineDose(medicine.id, reminderTime);
        final existingIdentity = notificationIds[id];
        if (existingIdentity != null && existingIdentity != identity) {
          throw StateError(
            'Two medicine reminders have the same notification ID.',
          );
        }
        notificationIds[id] = identity;
      }
    }

    await _removeObsoleteMedicineNotifications(notificationIds.keys.toSet());

    final preferences = await SharedPreferences.getInstance();
    final soundUri = _isAndroid ? preferences.getString(_soundUriKey) : null;
    final details = _notificationDetails(
      channelId: _channelIdForSound(soundUri),
      soundUri: soundUri,
    );
    final now = timezone.TZDateTime.now(timezone.local);

    for (final medicine in medicines) {
      for (final reminderTime in medicine.reminderTimes) {
        var scheduledTime = timezone.TZDateTime(
          timezone.local,
          now.year,
          now.month,
          now.day,
          reminderTime.hour,
          reminderTime.minute,
        );
        if (!scheduledTime.isAfter(now)) {
          scheduledTime = timezone.TZDateTime(
            timezone.local,
            now.year,
            now.month,
            now.day + 1,
            reminderTime.hour,
            reminderTime.minute,
          );
        }

        final payload = _dosePayload(medicine, reminderTime);
        await _plugin.zonedSchedule(
          id: notificationIdForMedicineDose(medicine.id, reminderTime),
          title: '💊 Medicine Reminder',
          body: "It's time to take ${medicine.name} (${medicine.dosage}).",
          scheduledDate: scheduledTime,
          notificationDetails: details,
          androidScheduleMode: _scheduleMode,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: jsonEncode(payload),
        );
      }
    }

    return MedicineNotificationStatus(
      notificationsEnabled: notificationsEnabled,
      exactAlarmsEnabled: exactAlarmsEnabled,
    );
  }

  AndroidFlutterLocalNotificationsPlugin get _androidPlugin => _plugin
      .resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin
      >()!;

  Future<void> _updateLocalTimezone() async {
    final localTimezone = await FlutterTimezone.getLocalTimezone();
    timezone.setLocalLocation(timezone.getLocation(localTimezone.identifier));
  }

  NotificationDetails _notificationDetails({
    required String channelId,
    required String? soundUri,
  }) {
    return NotificationDetails(
      android: AndroidNotificationDetails(
        channelId,
        'Medicine reminders',
        channelDescription: 'Daily reminders for scheduled medicines',
        importance: Importance.max,
        priority: Priority.max,
        playSound: true,
        enableVibration: true,
        sound: soundUri == null ? null : UriAndroidNotificationSound(soundUri),
        audioAttributesUsage: AudioAttributesUsage.alarm,
        actions: const [
          AndroidNotificationAction(
            _markTakenAction,
            'Taken',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(
            _markSkippedAction,
            'Skipped',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(
            _snoozeFiveAction,
            'Snooze 5m',
            showsUserInterface: true,
          ),
          AndroidNotificationAction(
            _snoozeTenAction,
            'Snooze 10m',
            showsUserInterface: true,
          ),
        ],
      ),
      iOS: const DarwinNotificationDetails(
        presentAlert: true,
        presentSound: true,
      ),
    );
  }

  Future<void> _removeObsoleteMedicineNotifications(
    Set<int> currentNotificationIds,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final storedVersion = preferences.getInt(_scheduleVersionKey);
    if (storedVersion != _scheduleVersion) {
      await _plugin.cancelAll();
      final didSave = await preferences.setInt(
        _scheduleVersionKey,
        _scheduleVersion,
      );
      if (!didSave) {
        throw StateError(
          'The notification schedule version could not be saved.',
        );
      }
      return;
    }

    final pendingNotifications = await _plugin.pendingNotificationRequests();
    for (final pending in pendingNotifications) {
      final payload = pending.payload;
      if (payload == null) continue;

      final decoded = jsonDecode(payload);
      if (decoded is! Map<String, dynamic>) continue;
      if (decoded['kind'] == 'medicine_reminder' &&
          !currentNotificationIds.contains(pending.id)) {
        await _plugin.cancel(id: pending.id);
      }
    }
  }

  Map<String, Object> _dosePayload(
    MedicineFormData medicine,
    TimeOfDay reminderTime, {
    String kind = 'medicine_reminder',
  }) => {
    'kind': kind,
    'medicineId': medicine.id,
    'statusId': medicine.doseStatusId(reminderTime),
    'medicineName': medicine.name,
    'dosage': medicine.dosage,
    'hour': reminderTime.hour,
    'minute': reminderTime.minute,
  };

  @visibleForTesting
  static int notificationIdForMedicineDose(
    String medicineId,
    TimeOfDay reminderTime,
  ) => _stableHash(
    'medicine:$medicineId:${reminderTime.hour}:${reminderTime.minute}',
  );

  static int _snoozeNotificationId(String medicineId, int nowMicros) =>
      0x40000000 | _stableHash('snooze:$medicineId:$nowMicros');

  static int _stableHash(String value) {
    var hash = 0;
    for (final codeUnit in value.codeUnits) {
      hash = ((hash ^ codeUnit) * 16777619) & 0x3fffffff;
    }
    return hash;
  }

  static String _channelIdForSound(String? soundUri) {
    if (soundUri == null) return _defaultChannelId;
    return 'medicine_reminders_${_stableHash(soundUri).toRadixString(16)}';
  }

  void _receiveNotificationResponse(NotificationResponse response) {
    unawaited(_handleNotificationResponseSafely(response));
  }

  Future<void> _handleNotificationResponseSafely(
    NotificationResponse response,
  ) async {
    try {
      await _handleNotificationResponse(response);
    } catch (error, stackTrace) {
      debugPrint('Medicine notification action failed: $error\n$stackTrace');
    }
  }

  Future<void> _handleNotificationResponse(
    NotificationResponse response,
  ) async {
    final actionId = response.actionId;
    if (actionId == null) {
      if (response.payload == null) return;
      final payload = _parseDosePayload(response.payload);
      lastOpenedReminder = '${payload['medicineName']} (${payload['dosage']})';
      notificationOpenRevision.value++;
      return;
    }

    final payload = _parseDosePayload(response.payload);
    switch (actionId) {
      case _markTakenAction:
      case _markSkippedAction:
        final status = actionId == _markTakenAction
            ? MedicineDoseStatus.taken
            : MedicineDoseStatus.skipped;
        final reminderTime = TimeOfDay(
          hour: payload['hour']! as int,
          minute: payload['minute']! as int,
        );
        final scheduledDate = _dateForReminder(reminderTime);
        await MedicineStore().saveDoseStatus(
          date: scheduledDate,
          medicineId: payload['statusId']! as String,
          status: status,
          medicineName: payload['medicineName']! as String,
          dosage: payload['dosage']! as String,
          reminderTime: reminderTime,
        );
        doseActionRevision.value++;
        break;
      case _snoozeFiveAction:
        await _snooze(payload, const Duration(minutes: 5));
        break;
      case _snoozeTenAction:
        await _snooze(payload, const Duration(minutes: 10));
        break;
      default:
        return;
    }
  }

  Map<String, Object?> _parseDosePayload(String? value) {
    if (value == null) {
      throw const FormatException('The reminder data is missing.');
    }
    final decoded = jsonDecode(value);
    if (decoded is! Map<String, dynamic> ||
        (decoded['kind'] != 'medicine_reminder' &&
            decoded['kind'] != 'medicine_snooze') ||
        decoded['medicineId'] is! String ||
        decoded['statusId'] is! String ||
        decoded['medicineName'] is! String ||
        decoded['dosage'] is! String ||
        decoded['hour'] is! int ||
        decoded['minute'] is! int) {
      throw const FormatException('The reminder data is invalid.');
    }
    final hour = decoded['hour']! as int;
    final minute = decoded['minute']! as int;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) {
      throw const FormatException('The reminder time is invalid.');
    }
    return decoded;
  }

  Future<void> _snooze(Map<String, Object?> payload, Duration duration) async {
    final preferences = await SharedPreferences.getInstance();
    final soundUri = _isAndroid ? preferences.getString(_soundUriKey) : null;
    final now = timezone.TZDateTime.now(timezone.local);
    final snoozeAt = now.add(duration);
    final snoozePayload = <String, Object?>{
      ...payload,
      'kind': 'medicine_snooze',
    };

    if (_isAndroid) {
      final exactAlarmsEnabled =
          await _androidPlugin.canScheduleExactNotifications() ?? false;
      _scheduleMode = exactAlarmsEnabled
          ? AndroidScheduleMode.exactAllowWhileIdle
          : AndroidScheduleMode.inexactAllowWhileIdle;
    }

    await _plugin.zonedSchedule(
      id: _snoozeNotificationId(
        payload['medicineId']! as String,
        DateTime.now().microsecondsSinceEpoch,
      ),
      title: '💊 Medicine Reminder',
      body:
          "It's time to take ${payload['medicineName']} "
          "(${payload['dosage']}).",
      scheduledDate: snoozeAt,
      notificationDetails: _notificationDetails(
        channelId: _channelIdForSound(soundUri),
        soundUri: soundUri,
      ),
      androidScheduleMode: _scheduleMode,
      payload: jsonEncode(snoozePayload),
    );
  }

  DateTime _dateForReminder(TimeOfDay reminderTime) {
    final now = DateTime.now();
    final todayAtReminderTime = DateTime(
      now.year,
      now.month,
      now.day,
      reminderTime.hour,
      reminderTime.minute,
    );
    final doseDay = now.isBefore(todayAtReminderTime)
        ? now.subtract(const Duration(days: 1))
        : now;
    return DateTime(doseDay.year, doseDay.month, doseDay.day);
  }
}
