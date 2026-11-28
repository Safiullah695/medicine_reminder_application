import 'dart:async';

import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../data/medicine_notification_service.dart';
import '../data/medicine_store.dart';
import '../models/medicine_form_data.dart';

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final _medicineStore = MedicineStore();
  final _notificationService = MedicineNotificationService.instance;
  List<MedicineHistoryEntry> _history = [];
  String _filter = 'All';
  bool _isLoading = true;
  String? _loadError;

  @override
  void initState() {
    super.initState();
    _notificationService.doseActionRevision.addListener(_reloadHistory);
    _loadHistory();
  }

  @override
  void dispose() {
    _notificationService.doseActionRevision.removeListener(_reloadHistory);
    super.dispose();
  }

  void _reloadHistory() {
    unawaited(_loadHistory());
  }

  Future<void> _loadHistory() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });

    try {
      final history = await _medicineStore.loadHistory();
      if (!mounted) return;
      setState(() {
        _history = history;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadError = 'Could not load medicine history: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filteredHistory = _history.where((entry) {
      if (_filter == 'Taken') {
        return entry.status == MedicineDoseStatus.taken;
      }
      if (_filter == 'Skipped') {
        return entry.status == MedicineDoseStatus.skipped;
      }
      return true;
    }).toList();

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Medicine history',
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
                        onPressed: _loadHistory,
                        child: const Text('Try again'),
                      ),
                    ],
                  ),
                ),
              )
            : Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(22, 12, 22, 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Text(
                            '${filteredHistory.length} '
                            '${filteredHistory.length == 1 ? 'record' : 'records'}',
                            style: const TextStyle(
                              color: AppTheme.muted,
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        PopupMenuButton<String>(
                          onSelected: (value) {
                            setState(() {
                              _filter = value;
                            });
                          },
                          itemBuilder: (context) => const [
                            PopupMenuItem(value: 'All', child: Text('All')),
                            PopupMenuItem(value: 'Taken', child: Text('Taken')),
                            PopupMenuItem(
                              value: 'Skipped',
                              child: Text('Skipped'),
                            ),
                          ],
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(
                                color: const Color(0xFFE8EFEB),
                              ),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  _filter,
                                  style: const TextStyle(
                                    color: AppTheme.ink,
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.keyboard_arrow_down_rounded,
                                  size: 18,
                                  color: AppTheme.muted,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: filteredHistory.isEmpty
                        ? const _EmptyHistory()
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(22, 8, 22, 28),
                            children: filteredHistory.map((entry) {
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: _HistoryCard(entry: entry),
                              );
                            }).toList(),
                          ),
                  ),
                ],
              ),
      ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.entry});

  final MedicineHistoryEntry entry;

  @override
  Widget build(BuildContext context) {
    final isTaken = entry.status == MedicineDoseStatus.taken;
    final scheduledTime = entry.reminderTime == null
        ? null
        : MaterialLocalizations.of(
            context,
          ).formatTimeOfDay(entry.reminderTime!);
    final dateText =
        '${entry.scheduledDate.day.toString().padLeft(2, '0')}/'
        '${entry.scheduledDate.month.toString().padLeft(2, '0')}/'
        '${entry.scheduledDate.year}';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFE8EFEB)),
      ),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: (isTaken ? AppTheme.green : const Color(0xFFC78920))
                  .withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(15),
            ),
            child: Icon(
              isTaken ? Icons.check_circle_rounded : Icons.skip_next_rounded,
              color: isTaken ? AppTheme.green : const Color(0xFFC78920),
              size: 25,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  entry.medicineName,
                  style: const TextStyle(
                    color: AppTheme.ink,
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  [
                    if (entry.dosage.isNotEmpty) entry.dosage,
                    dateText,
                    ?scheduledTime,
                  ].join(' · '),
                  style: const TextStyle(color: AppTheme.muted, fontSize: 12),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(
              color: (isTaken ? AppTheme.green : const Color(0xFFFFF6E5))
                  .withValues(alpha: isTaken ? 0.1 : 1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(
              isTaken ? 'Taken' : 'Skipped',
              style: TextStyle(
                color: isTaken ? AppTheme.green : const Color(0xFFC78920),
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _EmptyHistory extends StatelessWidget {
  const _EmptyHistory();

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
                Icons.history_rounded,
                color: AppTheme.green,
                size: 36,
              ),
            ),
            const SizedBox(height: 18),
            const Text(
              'No medicine history yet',
              textAlign: TextAlign.center,
              style: TextStyle(
                color: AppTheme.ink,
                fontSize: 18,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'Taken and skipped doses will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppTheme.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}
