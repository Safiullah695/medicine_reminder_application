import 'dart:async';

import 'package:flutter/material.dart';

import '../components/bottom_nav_bar.dart';
import '../components/top_header.dart';
import '../core/theme/app_theme.dart';
import '../data/medicine_notification_service.dart';
import '../data/medicine_store.dart';
import '../data/profile_store.dart';
import '../models/medicine_form_data.dart';
import 'add_medicine_screen.dart';
import 'history_screen.dart';
import 'profile_screen.dart';
import 'reminder_screen.dart';
import 'schedule_screen.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> with WidgetsBindingObserver {
  int _selectedTabIndex = 0;
  final List<MedicineFormData> _medicines = [];
  final _medicineStore = MedicineStore();
  final _notificationService = MedicineNotificationService.instance;
  final _profileStore = ProfileStore();
  final DateTime _statusDate = DateTime.now();
  late final Future<void> _medicinesLoaded;
  late final Future<void> _doseStatusesLoaded;
  Map<String, MedicineDoseStatus> _doseStatuses = {};
  Object? _medicineLoadError;
  String? _username;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _notificationService.doseActionRevision.addListener(
      _onNotificationDoseAction,
    );
    _notificationService.notificationOpenRevision.addListener(
      _onNotificationOpened,
    );
    _medicinesLoaded = _loadMedicines();
    _doseStatusesLoaded = _loadDoseStatuses(_statusDate);
    _loadUsername();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _notificationService.doseActionRevision.removeListener(
      _onNotificationDoseAction,
    );
    _notificationService.notificationOpenRevision.removeListener(
      _onNotificationOpened,
    );
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      unawaited(_refreshReminders());
    }
  }

  void _onNotificationDoseAction() {
    if (mounted) {
      unawaited(_loadDoseStatuses(_statusDate));
    }
  }

  void _onNotificationOpened() {
    final reminder = _notificationService.lastOpenedReminder;
    if (mounted && reminder != null) {
      _showMessage('Reminder: $reminder');
    }
  }

  Future<void> _refreshReminders() async {
    await _medicinesLoaded;
    if (!mounted || _medicineLoadError != null) return;
    try {
      await _notificationService.scheduleMedicines(_medicines);
    } catch (error) {
      if (mounted) {
        _showMessage('Could not refresh medicine reminders: $error');
      }
    }
  }

  Future<void> _loadUsername() async {
    try {
      final username = await _profileStore.loadUsername();
      if (!mounted) return;
      setState(() {
        _username = username;
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not load your profile name: $error');
    }
  }

  Future<void> _loadMedicines() async {
    late final List<MedicineFormData> medicines;
    try {
      medicines = await _medicineStore.load();
      if (!mounted) return;
      setState(() {
        _medicines
          ..clear()
          ..addAll(medicines);
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _medicineLoadError = error;
      });
      _showMessage('Could not load the saved medicine schedule: $error');
      return;
    }

    try {
      final status = await _notificationService.scheduleMedicines(medicines);
      if (medicines.isNotEmpty) {
        _showReminderPermissionStatus(status);
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not schedule medicine reminders: $error');
      }
    }
  }

  Future<void> _loadDoseStatuses(DateTime date) async {
    try {
      final statuses = await _medicineStore.loadDoseStatuses(date);
      if (!mounted) return;
      setState(() {
        _doseStatuses = statuses;
      });
    } catch (error) {
      if (!mounted) return;
      _showMessage('Could not load medicine progress: $error');
    }
  }

  int get _completedDoses => _medicines
      .where(
        (medicine) =>
            medicine.reminderTimes.isNotEmpty &&
            medicine.reminderTimes.every(
              (time) =>
                  _doseStatuses[medicine.doseStatusId(time)] ==
                  MedicineDoseStatus.taken,
            ),
      )
      .length;

  Future<bool> _waitForMedicines() async {
    await _medicinesLoaded;
    if (_medicineLoadError == null) return true;
    if (mounted) {
      _showMessage(
        'The saved medicine schedule could not be loaded. Please restart the app and try again.',
      );
    }
    return false;
  }

  Future<void> _addMedicine() async {
    if (!await _waitForMedicines() || !mounted) return;

    final medicine = await Navigator.of(context).push<MedicineFormData>(
      MaterialPageRoute(builder: (_) => const AddMedicineScreen()),
    );
    if (!mounted || medicine == null) return;

    final updatedMedicines = [..._medicines, medicine];
    await _persistMedicines(
      updatedMedicines,
      successMessage: '${medicine.name} added',
      requestNotificationPermissions: true,
    );
  }

  Future<void> _editMedicine(int index) async {
    if (!await _waitForMedicines() || !mounted) return;

    final existingMedicine = _medicines[index];
    final updatedMedicine = await Navigator.of(context).push<MedicineFormData>(
      MaterialPageRoute(
        builder: (_) => AddMedicineScreen(initialMedicine: existingMedicine),
      ),
    );
    if (!mounted || updatedMedicine == null) return;

    final updatedMedicines = List<MedicineFormData>.of(_medicines);
    updatedMedicines[index] = updatedMedicine;
    await _persistMedicines(
      updatedMedicines,
      successMessage: '${updatedMedicine.name} updated',
      requestNotificationPermissions: true,
    );
  }

  Future<void> _deleteMedicine(int index) async {
    if (!await _waitForMedicines() || !mounted) return;

    final medicine = _medicines[index];
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text('Delete ${medicine.name}?'),
        content: const Text(
          'This medicine will be removed from your schedule.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: FilledButton.styleFrom(backgroundColor: AppTheme.green),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    final updatedMedicines = List<MedicineFormData>.of(_medicines)
      ..removeAt(index);
    await _persistMedicines(
      updatedMedicines,
      successMessage: '${medicine.name} deleted',
    );
  }

  Future<void> _persistMedicines(
    List<MedicineFormData> medicines, {
    required String successMessage,
    bool requestNotificationPermissions = false,
  }) async {
    try {
      await _medicineStore.save(medicines);
      if (!mounted) return;
      setState(() {
        _medicines
          ..clear()
          ..addAll(medicines);
      });
    } catch (error) {
      if (mounted) {
        _showMessage('Could not save medicine changes: $error');
      }
      return;
    }

    try {
      final status = await _notificationService.scheduleMedicines(
        medicines,
        requestPermissions: requestNotificationPermissions,
      );
      if (!mounted) return;
      _showReminderPermissionStatus(status, successMessage: successMessage);
    } catch (error) {
      if (mounted) {
        _showMessage(
          'Medicine saved, but reminders could not be scheduled: $error',
        );
      }
    }
  }

  void _showReminderPermissionStatus(
    MedicineNotificationStatus status, {
    String? successMessage,
  }) {
    if (!mounted) return;
    if (!status.notificationsEnabled) {
      _showSettingsMessage(
        'Medicine saved, but notifications are disabled. Enable them to receive reminders.',
        actionLabel: 'Open settings',
        openSettings: _notificationService.openNotificationSettings,
      );
    } else if (!status.exactAlarmsEnabled) {
      _showSettingsMessage(
        '${successMessage ?? 'Medicine reminders are active'}. Exact alarm access is off, so reminders may arrive late.',
        actionLabel: 'Enable exact alarms',
        openSettings: _notificationService.openExactAlarmSettings,
      );
    } else if (successMessage != null) {
      _showMessage(successMessage);
    }
  }

  Future<void> _openSchedule() async {
    if (!await _waitForMedicines() || !mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ScheduleScreen(
          medicines: List<MedicineFormData>.unmodifiable(_medicines),
        ),
      ),
    );
  }

  Future<void> _openReminders() async {
    if (!await _waitForMedicines() || !mounted) return;
    await _doseStatusesLoaded;
    if (!mounted) return;

    await Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ReminderScreen(
          medicines: List<MedicineFormData>.unmodifiable(_medicines),
          date: _statusDate,
        ),
      ),
    );
    if (!mounted) return;
    await _loadDoseStatuses(_statusDate);
  }

  Future<void> _chooseNotificationSound() async {
    try {
      final selected = await _notificationService.chooseNotificationSound();
      if (!mounted || !selected) return;

      await _notificationService.scheduleMedicines(_medicines);
      if (!mounted) return;
      final soundTitle = await _notificationService.selectedSoundTitle;
      if (mounted) {
        _showMessage('Reminder sound set to $soundTitle');
      }
    } catch (error) {
      if (mounted) {
        _showMessage('Could not change the reminder sound: $error');
      }
    }
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _showSettingsMessage(
    String message, {
    required String actionLabel,
    required Future<void> Function() openSettings,
  }) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        action: SnackBarAction(
          label: actionLabel,
          onPressed: () => unawaited(_openSettings(openSettings)),
        ),
      ),
    );
  }

  Future<void> _openSettings(Future<void> Function() openSettings) async {
    try {
      await openSettings();
    } catch (error) {
      if (mounted) {
        _showMessage('Could not open notification settings: $error');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final timeOfDayGreeting = switch (now.hour) {
      < 12 => 'Good morning',
      < 17 => 'Good afternoon',
      _ => 'Good evening',
    };
    final greeting = _username == null
        ? '$timeOfDayGreeting!'
        : '$timeOfDayGreeting, $_username!';

    return Scaffold(
      body: SafeArea(
        child: CustomScrollView(
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
              sliver: SliverList(
                delegate: SliverChildListDelegate([
                  TopHeader(
                    greeting: greeting,
                    onNotificationsTap: _chooseNotificationSound,
                  ),
                  if (_medicines.isNotEmpty) ...[
                    const SizedBox(height: 26),
                    _DailyProgressCard(
                      completedDoses: _completedDoses,
                      totalDoses: _medicines.length,
                    ),
                  ],
                  const SizedBox(height: 30),
                  _SectionHeading(
                    title: 'Your medicines',
                    action: 'View all',
                    onActionTap: _openReminders,
                  ),
                  const SizedBox(height: 14),
                  if (_medicines.isEmpty)
                    const _EmptyMedicinesCard()
                  else
                    for (var index = 0; index < _medicines.length; index++)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _ScheduleItem(
                          trailing: PopupMenuButton<String>(
                            tooltip:
                                'Medicine actions for ${_medicines[index].name}',
                            onSelected: (action) {
                              if (action == 'edit') {
                                _editMedicine(index);
                              } else if (action == 'delete') {
                                _deleteMedicine(index);
                              }
                            },
                            itemBuilder: (context) => const [
                              PopupMenuItem(value: 'edit', child: Text('Edit')),
                              PopupMenuItem(
                                value: 'delete',
                                child: Text('Delete'),
                              ),
                            ],
                          ),
                          time: _medicines[index].reminderTimes
                              .map(
                                (time) => MaterialLocalizations.of(
                                  context,
                                ).formatTimeOfDay(time),
                              )
                              .join('\n'),
                          name: _medicines[index].name,
                          details:
                              '${_medicines[index].dosage} · ${_medicines[index].frequency}',
                          icon: Icons.medication_outlined,
                          iconColor: AppTheme.green,
                          status: 'Added',
                          isComplete: false,
                        ),
                      ),
                  const SizedBox(height: 20),
                  const _TipCard(),
                ]),
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: BottomNavBar(
        selectedIndex: _selectedTabIndex,
        onDestinationSelected: (index) async {
          if (index == 1) {
            await _openSchedule();
            return;
          }
          if (index == 2) {
            await _addMedicine();
            return;
          }
          if (index == 3) {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const HistoryScreen()),
            );
            return;
          }
          if (index == 4) {
            await Navigator.of(context).push<void>(
              MaterialPageRoute(builder: (_) => const ProfileScreen()),
            );
            if (mounted) await _loadUsername();
            return;
          }
          setState(() {
            _selectedTabIndex = index;
          });
        },
      ),
    );
  }
}

class _DailyProgressCard extends StatelessWidget {
  const _DailyProgressCard({
    required this.completedDoses,
    required this.totalDoses,
  });

  final int completedDoses;
  final int totalDoses;

  @override
  Widget build(BuildContext context) {
    final progress = completedDoses / totalDoses;
    final medicineLabel = totalDoses == 1 ? 'medicine' : 'medicines';

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: AppTheme.green,
        borderRadius: BorderRadius.circular(24),
        boxShadow: [
          BoxShadow(
            color: AppTheme.green.withValues(alpha: 0.18),
            blurRadius: 22,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            "Today's progress",
            style: TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            '$completedDoses of $totalDoses $medicineLabel taken',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: LinearProgressIndicator(
              value: progress,
              minHeight: 8,
              backgroundColor: Colors.white.withValues(alpha: 0.25),
              valueColor: const AlwaysStoppedAnimation<Color>(
                Color(0xFFFFD889),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            completedDoses == totalDoses
                ? 'You are all caught up!'
                : '${totalDoses - completedDoses} remaining today',
            style: const TextStyle(
              color: Color(0xFFD8F0E7),
              fontSize: 12,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyMedicinesCard extends StatelessWidget {
  const _EmptyMedicinesCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(22),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EFEB)),
      ),
      child: const Column(
        children: [
          Icon(Icons.medication_outlined, color: AppTheme.green, size: 34),
          SizedBox(height: 10),
          Text(
            'No medicines added yet',
            style: TextStyle(
              color: AppTheme.ink,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          SizedBox(height: 5),
          Text(
            'Add a medicine to see it on your home screen.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppTheme.muted, fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({
    required this.title,
    required this.action,
    this.onActionTap,
  });

  final String title;
  final String action;
  final VoidCallback? onActionTap;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              color: AppTheme.ink,
              fontSize: 18,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        if (onActionTap == null)
          Text(
            action,
            style: const TextStyle(
              color: AppTheme.green,
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          TextButton(
            onPressed: onActionTap,
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: Size.zero,
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              action,
              style: const TextStyle(
                color: AppTheme.green,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
      ],
    );
  }
}

class _ScheduleItem extends StatelessWidget {
  const _ScheduleItem({
    required this.time,
    required this.name,
    required this.details,
    required this.icon,
    required this.iconColor,
    required this.status,
    required this.isComplete,
    this.trailing,
  });

  final String time;
  final String name;
  final String details;
  final IconData icon;
  final Color iconColor;
  final String status;
  final bool isComplete;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE8EFEB)),
      ),
      child: Row(
        children: [
          SizedBox(
            width: 67,
            child: Text(
              time,
              style: const TextStyle(
                color: AppTheme.muted,
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: iconColor.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: iconColor, size: 20),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  details,
                  style: const TextStyle(color: AppTheme.muted, fontSize: 10),
                ),
              ],
            ),
          ),
          if (trailing == null)
            Text(
              status,
              style: TextStyle(
                color: isComplete ? AppTheme.green : const Color(0xFFE5A634),
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            )
          else
            trailing!,
        ],
      ),
    );
  }
}

class _TipCard extends StatelessWidget {
  const _TipCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF6E5),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.lightbulb_outline_rounded, color: Color(0xFFC78920)),
          SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'A friendly tip',
                  style: TextStyle(
                    color: AppTheme.ink,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Taking your medicine at the same time each day can help build a routine.',
                  style: TextStyle(
                    color: AppTheme.muted,
                    fontSize: 11,
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
