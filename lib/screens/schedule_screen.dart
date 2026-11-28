import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/medicine_form_data.dart';

class ScheduleScreen extends StatelessWidget {
  const ScheduleScreen({super.key, required this.medicines});

  final List<MedicineFormData> medicines;

  @override
  Widget build(BuildContext context) {
    final sortedMedicines = List<MedicineFormData>.of(medicines)
      ..sort((first, second) {
        final firstMinutes =
            first.reminderTimes.first.hour * 60 +
            first.reminderTimes.first.minute;
        final secondMinutes =
            second.reminderTimes.first.hour * 60 +
            second.reminderTimes.first.minute;
        return firstMinutes.compareTo(secondMinutes);
      });

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Medicine schedule',
          style: TextStyle(
            color: AppTheme.ink,
            fontSize: 20,
            fontWeight: FontWeight.w700,
          ),
        ),
        centerTitle: true,
        backgroundColor: AppTheme.background,
        surfaceTintColor: Colors.transparent,
      ),
      body: SafeArea(
        child: sortedMedicines.isEmpty
            ? const _EmptySchedule()
            : ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                children: [
                  Text(
                    '${sortedMedicines.length} '
                    '${sortedMedicines.length == 1 ? 'medicine' : 'medicines'} '
                    'scheduled',
                    style: const TextStyle(
                      color: AppTheme.muted,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 16),
                  ...sortedMedicines.map(
                    (medicine) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _MedicineScheduleCard(medicine: medicine),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _MedicineScheduleCard extends StatelessWidget {
  const _MedicineScheduleCard({required this.medicine});

  final MedicineFormData medicine;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EFEB)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5EF),
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.medication_rounded,
              color: AppTheme.green,
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  medicine.name,
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${medicine.dosage} · ${medicine.frequency}',
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: medicine.reminderTimes.map((reminderTime) {
                    final formattedTime = MaterialLocalizations.of(
                      context,
                    ).formatTimeOfDay(reminderTime);
                    return Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFEAF5EF),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        formattedTime,
                        style: const TextStyle(
                          color: AppTheme.green,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                if (medicine.notes.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Text(
                    medicine.notes,
                    style: const TextStyle(
                      color: AppTheme.ink,
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptySchedule extends StatelessWidget {
  const _EmptySchedule();

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 76,
              height: 76,
              decoration: const BoxDecoration(
                color: Color(0xFFEAF5EF),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.calendar_month_rounded,
                color: AppTheme.green,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No medicines scheduled yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add a medicine to see its reminder time here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
