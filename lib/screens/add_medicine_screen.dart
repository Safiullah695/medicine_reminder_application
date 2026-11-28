import 'package:flutter/material.dart';

import '../core/theme/app_theme.dart';
import '../models/medicine_form_data.dart';

class AddMedicineScreen extends StatefulWidget {
  const AddMedicineScreen({super.key, this.initialMedicine});

  final MedicineFormData? initialMedicine;

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  static const _frequencies = [
    'Once daily',
    'Twice daily',
    'Three times daily',
    'Four times daily',
    'As needed',
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _dosageController = TextEditingController();
  final _notesController = TextEditingController();

  String _frequency = _frequencies.first;
  List<TimeOfDay> _reminderTimes = [const TimeOfDay(hour: 8, minute: 0)];

  @override
  void dispose() {
    _nameController.dispose();
    _dosageController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    final medicine = widget.initialMedicine;
    if (medicine == null) return;

    _nameController.text = medicine.name;
    _dosageController.text = medicine.dosage;
    _notesController.text = medicine.notes;
    _frequency = medicine.frequency;
    _reminderTimes = MedicineFormData.normalizeReminderTimes(
      _frequency,
      medicine.reminderTimes,
    );
  }

  Future<void> _selectReminderTime(int index) async {
    final selectedTime = await showTimePicker(
      context: context,
      initialTime: _reminderTimes[index],
    );
    if (selectedTime == null || !mounted) return;

    if (_reminderTimes.asMap().entries.any(
      (entry) => entry.key != index && entry.value == selectedTime,
    )) {
      _showMessage('Choose a different time for each reminder.');
      return;
    }

    setState(() {
      _reminderTimes[index] = selectedTime;
    });
  }

  void _updateFrequency(String frequency) {
    setState(() {
      _frequency = frequency;
      _reminderTimes = MedicineFormData.normalizeReminderTimes(
        frequency,
        _reminderTimes,
      );
    });
  }

  void _showMessage(String message) {
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  void _saveMedicine() {
    if (!_formKey.currentState!.validate()) return;

    Navigator.of(context).pop(
      MedicineFormData(
        id:
            widget.initialMedicine?.id ??
            DateTime.now().microsecondsSinceEpoch.toString(),
        name: _nameController.text.trim(),
        dosage: _dosageController.text.trim(),
        frequency: _frequency,
        reminderTimes: List<TimeOfDay>.unmodifiable(_reminderTimes),
        notes: _notesController.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.initialMedicine == null ? 'Add medicine' : 'Edit medicine',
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
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 12, 22, 28),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF5EF),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.medication_rounded,
                          color: AppTheme.green,
                          size: 30,
                        ),
                        const SizedBox(width: 14),
                        Expanded(
                          child: Text(
                            widget.initialMedicine == null
                                ? 'Keep your routine on track. Add the details below to set up a reminder.'
                                : 'Update the details below to keep your medicine schedule accurate.',
                            style: TextStyle(
                              color: AppTheme.ink,
                              fontSize: 13,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 26),
                  _FieldLabel(label: 'Medicine name', required: true),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: _inputDecoration(
                      hint: 'e.g. Vitamin D3',
                      icon: Icons.medication_outlined,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a medicine name'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  _FieldLabel(label: 'Dosage', required: true),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _dosageController,
                    decoration: _inputDecoration(
                      hint: 'e.g. 1 tablet, 10 mg',
                      icon: Icons.straighten_rounded,
                    ),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the dosage'
                        : null,
                  ),
                  const SizedBox(height: 20),
                  const _FieldLabel(label: 'Frequency'),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: _frequency,
                    decoration: _inputDecoration(
                      hint: 'Select frequency',
                      icon: Icons.repeat_rounded,
                    ),
                    items: _frequencies
                        .map(
                          (frequency) => DropdownMenuItem(
                            value: frequency,
                            child: Text(frequency),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value != null) {
                        _updateFrequency(value);
                      }
                    },
                  ),
                  const SizedBox(height: 20),
                  for (
                    var index = 0;
                    index < _reminderTimes.length;
                    index++
                  ) ...[
                    _FieldLabel(
                      label: _reminderTimes.length == 1
                          ? 'Reminder time'
                          : 'Reminder ${index + 1} time',
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      key: Key('reminder_time_$index'),
                      readOnly: true,
                      onTap: () => _selectReminderTime(index),
                      decoration:
                          _inputDecoration(
                            hint: MaterialLocalizations.of(
                              context,
                            ).formatTimeOfDay(_reminderTimes[index]),
                            icon: Icons.access_time_rounded,
                          ).copyWith(
                            suffixIcon: const Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: AppTheme.muted,
                            ),
                          ),
                    ),
                    if (index < _reminderTimes.length - 1)
                      const SizedBox(height: 16),
                  ],
                  const SizedBox(height: 20),
                  const _FieldLabel(label: 'Notes (optional)'),
                  const SizedBox(height: 8),
                  TextFormField(
                    controller: _notesController,
                    minLines: 3,
                    maxLines: 5,
                    textCapitalization: TextCapitalization.sentences,
                    decoration: _inputDecoration(
                      hint: 'Add instructions, such as taking with food',
                      icon: Icons.notes_rounded,
                    ),
                  ),
                  const SizedBox(height: 28),
                  SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _saveMedicine,
                      icon: const Icon(Icons.check_rounded),
                      label: Text(
                        widget.initialMedicine == null
                            ? 'Save medicine'
                            : 'Save changes',
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: AppTheme.green,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        textStyle: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hint,
    required IconData icon,
  }) {
    return InputDecoration(
      hintText: hint,
      prefixIcon: Icon(icon, color: AppTheme.muted, size: 20),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 16),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Color(0xFFE8EFEB)),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: Color(0xFFE8EFEB)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(15),
        borderSide: const BorderSide(color: AppTheme.green, width: 1.5),
      ),
    );
  }
}

class _FieldLabel extends StatelessWidget {
  const _FieldLabel({required this.label, this.required = false});

  final String label;
  final bool required;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          label,
          style: const TextStyle(
            color: AppTheme.ink,
            fontSize: 14,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (required) ...[
          const SizedBox(width: 4),
          const Text(
            '*',
            style: TextStyle(color: Color(0xFFCE5A50), fontSize: 14),
          ),
        ],
      ],
    );
  }
}
