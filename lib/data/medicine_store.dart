import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/medicine_form_data.dart';

class MedicineStore {
  static const _storageKey = 'saved_medicines';
  static const _historyStorageKey = 'medicine_history';

  Future<List<MedicineFormData>> load() async {
    final preferences = await SharedPreferences.getInstance();
    final encodedMedicines = preferences.getString(_storageKey);
    if (encodedMedicines == null) return [];

    final decodedMedicines = jsonDecode(encodedMedicines);
    if (decodedMedicines is! List) {
      throw const FormatException('The saved medicine schedule is invalid.');
    }
    return [
      for (var index = 0; index < decodedMedicines.length; index++)
        MedicineFormData.fromJson(
          decodedMedicines[index],
          fallbackId: 'legacy-$index',
        ),
    ];
  }

  Future<void> save(List<MedicineFormData> medicines) async {
    final preferences = await SharedPreferences.getInstance();
    final didSave = await preferences.setString(
      _storageKey,
      jsonEncode(medicines.map((medicine) => medicine.toJson()).toList()),
    );
    if (!didSave) {
      throw StateError('The medicine schedule could not be saved.');
    }
  }

  Future<Map<String, MedicineDoseStatus>> loadDoseStatuses(
    DateTime date,
  ) async {
    final preferences = await SharedPreferences.getInstance();
    final encodedStatuses = preferences.getString(_statusStorageKey(date));
    if (encodedStatuses == null) return {};

    final decodedStatuses = jsonDecode(encodedStatuses);
    if (decodedStatuses is! Map<String, dynamic>) {
      throw const FormatException('The saved reminder statuses are invalid.');
    }

    return {
      for (final entry in decodedStatuses.entries)
        entry.key: switch (entry.value) {
          'taken' => MedicineDoseStatus.taken,
          'skipped' => MedicineDoseStatus.skipped,
          _ => throw const FormatException(
            'A saved reminder status is invalid.',
          ),
        },
    };
  }

  Future<void> saveDoseStatus({
    required DateTime date,
    required String medicineId,
    required MedicineDoseStatus status,
    String? medicineName,
    String? dosage,
    TimeOfDay? reminderTime,
  }) async {
    if (medicineId.isEmpty) {
      throw ArgumentError.value(medicineId, 'medicineId');
    }

    final statuses = await loadDoseStatuses(date);
    statuses[medicineId] = status;

    final preferences = await SharedPreferences.getInstance();
    final didSave = await preferences.setString(
      _statusStorageKey(date),
      jsonEncode({
        for (final entry in statuses.entries) entry.key: entry.value.name,
      }),
    );
    if (!didSave) {
      throw StateError('The reminder status could not be saved.');
    }

    await _recordHistoryEntry(
      date: date,
      medicineId: medicineId,
      status: status,
      medicineName: medicineName,
      dosage: dosage,
      reminderTime: reminderTime,
    );
  }

  Future<List<MedicineHistoryEntry>> loadHistory() async {
    final preferences = await SharedPreferences.getInstance();
    final encodedHistory = preferences.getString(_historyStorageKey);
    if (encodedHistory == null) return [];

    final decodedHistory = jsonDecode(encodedHistory);
    if (decodedHistory is! List) {
      throw const FormatException('The saved medicine history is invalid.');
    }

    final history = [
      for (final value in decodedHistory) MedicineHistoryEntry.fromJson(value),
    ];
    history.sort(
      (first, second) => second.recordedAt.compareTo(first.recordedAt),
    );
    return history;
  }

  Future<void> _recordHistoryEntry({
    required DateTime date,
    required String medicineId,
    required MedicineDoseStatus status,
    required String? medicineName,
    required String? dosage,
    required TimeOfDay? reminderTime,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final existingHistory = await loadHistory();
    final now = DateTime.now();
    final entry = MedicineHistoryEntry(
      medicineId: medicineId,
      medicineName: medicineName?.trim().isNotEmpty == true
          ? medicineName!
          : 'Recorded medicine',
      dosage: dosage?.trim() ?? '',
      reminderTime: reminderTime,
      status: status,
      scheduledDate: DateTime(date.year, date.month, date.day),
      recordedAt: now,
    );

    final updatedHistory = [entry, ...existingHistory];
    final didSave = await preferences.setString(
      _historyStorageKey,
      jsonEncode(updatedHistory.map((item) => item.toJson()).toList()),
    );
    if (!didSave) {
      throw StateError('The medicine history could not be saved.');
    }
  }

  String _statusStorageKey(DateTime date) =>
      'medicine_reminder_status_${date.year.toString().padLeft(4, '0')}-'
      '${date.month.toString().padLeft(2, '0')}-'
      '${date.day.toString().padLeft(2, '0')}';
}

class MedicineHistoryEntry {
  const MedicineHistoryEntry({
    required this.medicineId,
    required this.medicineName,
    required this.dosage,
    required this.reminderTime,
    required this.status,
    required this.scheduledDate,
    required this.recordedAt,
  });

  final String medicineId;
  final String medicineName;
  final String dosage;
  final TimeOfDay? reminderTime;
  final MedicineDoseStatus status;
  final DateTime scheduledDate;
  final DateTime recordedAt;

  Map<String, Object?> toJson() => {
    'medicineId': medicineId,
    'medicineName': medicineName,
    'dosage': dosage,
    'reminderHour': reminderTime?.hour,
    'reminderMinute': reminderTime?.minute,
    'status': status.name,
    'scheduledDate': scheduledDate.toIso8601String(),
    'recordedAt': recordedAt.toIso8601String(),
  };

  factory MedicineHistoryEntry.fromJson(Object? value) {
    if (value is! Map<String, dynamic>) {
      throw const FormatException('A saved history entry is invalid.');
    }

    final medicineId = value['medicineId'];
    final medicineName = value['medicineName'];
    final dosage = value['dosage'];
    final status = value['status'];
    final scheduledDate = value['scheduledDate'];
    final recordedAt = value['recordedAt'];
    final reminderHour = value['reminderHour'];
    final reminderMinute = value['reminderMinute'];

    if (medicineId is! String ||
        medicineName is! String ||
        dosage is! String ||
        status is! String ||
        scheduledDate is! String ||
        recordedAt is! String ||
        (reminderHour != null && reminderHour is! int) ||
        (reminderMinute != null && reminderMinute is! int)) {
      throw const FormatException('A saved history entry has invalid details.');
    }

    final parsedScheduledDate = DateTime.tryParse(scheduledDate);
    final parsedRecordedAt = DateTime.tryParse(recordedAt);
    final parsedStatus = switch (status) {
      'taken' => MedicineDoseStatus.taken,
      'skipped' => MedicineDoseStatus.skipped,
      _ => null,
    };
    if (parsedScheduledDate == null ||
        parsedRecordedAt == null ||
        parsedStatus == null) {
      throw const FormatException('A saved history entry has invalid details.');
    }

    TimeOfDay? reminderTime;
    if (reminderHour is int && reminderMinute is int) {
      reminderTime = TimeOfDay(hour: reminderHour, minute: reminderMinute);
    }
    return MedicineHistoryEntry(
      medicineId: medicineId,
      medicineName: medicineName,
      dosage: dosage,
      reminderTime: reminderTime,
      status: parsedStatus,
      scheduledDate: parsedScheduledDate,
      recordedAt: parsedRecordedAt,
    );
  }
}
