import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../data/medicine_notification_service.dart';
import '../data/medicine_store.dart';
import '../models/medicine_form_data.dart';

class ReminderScreen extends StatefulWidget {
  const ReminderScreen({
    super.key,
    required this.medicines,
    required this.date,
  });

  final List<MedicineFormData> medicines;
  final DateTime date;

  @override
  State<ReminderScreen> createState() => _ReminderScreenState();
}

class _ReminderScreenState extends State<ReminderScreen> {
  final _medicineStore = MedicineStore();
  final _notificationService = MedicineNotificationService.instance;
  final Set<String> _savingMedicineIds = {};

  Map<String, MedicineDoseStatus> _statuses = {};
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _notificationService.doseActionRevision.addListener(_reloadStatuses);
    _loadStatuses();
  }

  @override
  void dispose() {
    _notificationService.doseActionRevision.removeListener(_reloadStatuses);
    super.dispose();
  }

  void _reloadStatuses() {
    unawaited(_loadStatuses());
  }

  Future<void> _loadStatuses() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final statuses = await _medicineStore.loadDoseStatuses(widget.date);
      if (!mounted) return;
      setState(() {
        _statuses = statuses;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load reminder statuses: $error';
      });
    }
  }

  Future<void> _setStatus(
    _ScheduledDose dose,
    MedicineDoseStatus status,
  ) async {
    if (_savingMedicineIds.contains(dose.statusId)) return;
    setState(() {
      _savingMedicineIds.add(dose.statusId);
    });

    try {
      await _medicineStore.saveDoseStatus(
        date: widget.date,
        medicineId: dose.statusId,
        status: status,
        medicineName: dose.medicine.name,
        dosage: dose.medicine.dosage,
        reminderTime: dose.reminderTime,
      );
      if (!mounted) return;
      setState(() {
        _statuses[dose.statusId] = status;
        _savingMedicineIds.remove(dose.statusId);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _savingMedicineIds.remove(dose.statusId);
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not update ${dose.medicine.name}: $error'),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final sortedDoses =
        [
          for (final medicine in widget.medicines)
            for (final reminderTime in medicine.reminderTimes)
              _ScheduledDose(medicine: medicine, reminderTime: reminderTime),
        ]..sort((first, second) {
          final firstMinutes =
              first.reminderTime.hour * 60 + first.reminderTime.minute;
          final secondMinutes =
              second.reminderTime.hour * 60 + second.reminderTime.minute;
          return firstMinutes.compareTo(secondMinutes);
        });

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Reminders',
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
        child: _isLoading
            ? const Center(
                child: CircularProgressIndicator(color: AppTheme.green),
              )
            : _loadError != null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _loadError!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(color: AppTheme.ink),
                      ),
                      const SizedBox(height: 16),
                      OutlinedButton(
                        onPressed: _loadStatuses,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              )
            : sortedDoses.isEmpty
            ? const _EmptyReminders()
            : ListView(
                padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
                children: [
                  const Text(
                    'Your medicines for today',
                    style: TextStyle(
                      color: AppTheme.ink,
                      fontSize: 18,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Mark each scheduled dose as taken or skip it.',
                    style: TextStyle(color: AppTheme.muted, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  ...sortedDoses.map(
                    (dose) => Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: _ReminderCard(
                        medicine: dose.medicine,
                        reminderTime: dose.reminderTime,
                        status: _statuses[dose.statusId],
                        isSaving: _savingMedicineIds.contains(dose.statusId),
                        onMarkTaken: () =>
                            _setStatus(dose, MedicineDoseStatus.taken),
                        onSkip: () =>
                            _setStatus(dose, MedicineDoseStatus.skipped),
                        statusId: dose.statusId,
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _ScheduledDose {
  const _ScheduledDose({required this.medicine, required this.reminderTime});

  final MedicineFormData medicine;
  final TimeOfDay reminderTime;

  String get statusId => medicine.doseStatusId(reminderTime);
}

class _ReminderCard extends StatelessWidget {
  const _ReminderCard({
    required this.medicine,
    required this.reminderTime,
    required this.statusId,
    required this.status,
    required this.isSaving,
    required this.onMarkTaken,
    required this.onSkip,
  });

  final MedicineFormData medicine;
  final TimeOfDay reminderTime;
  final String statusId;
  final MedicineDoseStatus? status;
  final bool isSaving;
  final VoidCallback onMarkTaken;
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final time = MaterialLocalizations.of(
      context,
    ).formatTimeOfDay(reminderTime);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EFEB)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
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
                    const SizedBox(height: 5),
                    Text(
                      '${medicine.dosage} · ${medicine.frequency}',
                      style: const TextStyle(
                        color: AppTheme.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(
                time,
                style: const TextStyle(
                  color: AppTheme.green,
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          if (status != null) ...[
            const SizedBox(height: 14),
            Text(
              'Current status: ${status == MedicineDoseStatus.taken ? 'Taken' : 'Skipped'}',
              style: TextStyle(
                color: status == MedicineDoseStatus.taken
                    ? AppTheme.green
                    : const Color(0xFFC78920),
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  key: Key('mark-taken-$statusId'),
                  onPressed: isSaving ? null : onMarkTaken,
                  icon: const Icon(Icons.check_rounded, size: 18),
                  label: Text(
                    status == MedicineDoseStatus.taken ? 'Taken' : 'Mark taken',
                  ),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppTheme.green,
                    foregroundColor: Colors.white,
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: OutlinedButton.icon(
                  key: Key('mark-skipped-$statusId'),
                  onPressed: isSaving ? null : onSkip,
                  icon: const Icon(Icons.skip_next_rounded, size: 18),
                  label: Text(
                    status == MedicineDoseStatus.skipped
                        ? 'Skipped'
                        : 'Skip dose',
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.ink,
                    side: const BorderSide(color: Color(0xFFE0E9E4)),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _EmptyReminders extends StatelessWidget {
  const _EmptyReminders();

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
                Icons.notifications_none_rounded,
                color: AppTheme.green,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No reminders yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Add a medicine to track its reminder here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
