import 'package:flutter/material.dart';

class MedicineFormData {
  const MedicineFormData({
    this.id = '',
    required this.name,
    required this.dosage,
    required this.frequency,
    required this.reminderTimes,
    required this.notes,
  });

  static const _defaultReminderTimes = [
    TimeOfDay(hour: 8, minute: 0),
    TimeOfDay(hour: 12, minute: 0),
    TimeOfDay(hour: 16, minute: 0),
    TimeOfDay(hour: 20, minute: 0),
  ];

  final String id;
  final String name;
  final String dosage;
  final String frequency;
  final List<TimeOfDay> reminderTimes;
  final String notes;

  String doseStatusId(TimeOfDay reminderTime) =>
      '$id-${reminderTime.hour.toString().padLeft(2, '0')}-'
      '${reminderTime.minute.toString().padLeft(2, '0')}';

  static int remindersPerDay(String frequency) => switch (frequency) {
    'Twice daily' => 2,
    'Three times daily' => 3,
    'Four times daily' => 4,
    _ => 1,
  };

  static List<TimeOfDay> normalizeReminderTimes(
    String frequency,
    Iterable<TimeOfDay> reminderTimes,
  ) {
    final count = remindersPerDay(frequency);
    final normalizedTimes = <TimeOfDay>[];
    for (final time in reminderTimes) {
      if (!normalizedTimes.contains(time) && normalizedTimes.length < count) {
        normalizedTimes.add(time);
      }
    }
    for (final time in _defaultReminderTimes) {
      if (normalizedTimes.length == count) break;
      if (!normalizedTimes.contains(time)) normalizedTimes.add(time);
    }
    return normalizedTimes;
  }

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'dosage': dosage,
    'frequency': frequency,
    'reminderTimes': [
      for (final time in reminderTimes)
        {'hour': time.hour, 'minute': time.minute},
    ],
    'notes': notes,
  };

  factory MedicineFormData.fromJson(Object? value, {String? fallbackId}) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('A saved medicine has an invalid format.');
    }

    final id = value['id'];
    final name = value['name'];
    final dosage = value['dosage'];
    final frequency = value['frequency'];
    final savedReminderTimes = value['reminderTimes'];
    final notes = value['notes'];
    if ((id != null && id is! String) ||
        name is! String ||
        dosage is! String ||
        frequency is! String ||
        notes is! String ||
        (savedReminderTimes != null && savedReminderTimes is! List)) {
      throw const FormatException('A saved medicine has invalid details.');
    }

    final reminderTimes = savedReminderTimes == null
        ? [
            _timeOfDayFromJson({
              'hour': value['reminderHour'],
              'minute': value['reminderMinute'],
            }),
          ]
        : [
            for (final savedTime in savedReminderTimes)
              _timeOfDayFromJson(savedTime),
          ];
    if (reminderTimes.toSet().length != reminderTimes.length) {
      throw const FormatException(
        'A medicine cannot have duplicate reminder times.',
      );
    }

    return MedicineFormData(
      id: id is String && id.isNotEmpty ? id : fallbackId ?? '',
      name: name,
      dosage: dosage,
      frequency: frequency,
      reminderTimes: normalizeReminderTimes(frequency, reminderTimes),
      notes: notes,
    );
  }

  static TimeOfDay _timeOfDayFromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('A saved reminder time is invalid.');
    }

    final hour = value['hour'];
    final minute = value['minute'];
    if (hour is! int ||
        minute is! int ||
        hour < 0 ||
        hour > 23 ||
        minute < 0 ||
        minute > 59) {
      throw const FormatException('A saved reminder time is invalid.');
    }
    return TimeOfDay(hour: hour, minute: minute);
  }
}

enum MedicineDoseStatus { taken, skipped }
