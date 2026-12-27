import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/date_utils.dart';
import '../../core/utils/validators.dart';
import '../../core/widgets/app_components.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/signed_image.dart';
import '../../models/medicine.dart';
import '../../models/reminder.dart';
import '../../models/scan_result.dart';
import '../../providers/medicine_provider.dart';
import '../../providers/today_provider.dart';
import '../../repositories/medicine_repository.dart';
import 'widgets/medicine_photo_section.dart';
import 'widgets/medicine_stock_section.dart';
import 'widgets/schedule_editor_widget.dart';

/// Add or edit medicine course, schedule, optional photo, and optional stock.
class MedicineFormScreen extends StatefulWidget {
  const MedicineFormScreen({
    super.key,
    this.medicineId,
    this.prescriptionId,
    this.prescriptionImageUrl,
    this.prefill,
  });

  final String? medicineId;
  final String? prescriptionId;
  final String? prescriptionImageUrl;
  final ScannedMedicineItem? prefill;

  bool get isEditing => medicineId != null;

  @override
  State<MedicineFormScreen> createState() => _MedicineFormScreenState();
}

class _MedicineFormScreenState extends State<MedicineFormScreen> {
  static const _presetSlots = [
    (time: '08:00', label: 'Morning (8:00 AM)'),
    (time: '13:00', label: 'Afternoon (1:00 PM)'),
    (time: '21:00', label: 'Night (9:00 PM)'),
  ];

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _genericController = TextEditingController();
  final _dosageController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _doctorController = TextEditingController();
  final _stockQtyController = TextEditingController(text: '0');
  final _minStockController = TextEditingController(text: '5');

  Medicine? _existing;
  MedicineType _type = MedicineType.tablet;
  ReminderFrequency _regimen = ReminderFrequency.daily;
  DateTime _startDate = AppDateUtils.dateOnly(DateTime.now());
  DateTime? _endDate;
  bool _isOngoing = true;
  List<ReminderDraft> _reminders = const [
    ReminderDraft(reminderTime: '08:00', frequency: ReminderFrequency.daily),
  ];
  bool _trackStock = false;
  DateTime? _expiryDate;
  Uint8List? _newImageBytes;
  bool _removeExistingImage = false;
  bool _isDirty = false;
  bool _allowPop = false;

  @override
  void initState() {
    super.initState();
    final id = widget.medicineId;
    if (id != null) {
      final provider = context.read<MedicineProvider>();
      final existing = provider.findById(id);
      if (existing != null) {
        _existing = existing;
        _nameController.text = existing.name;
        _genericController.text = existing.genericName ?? '';
        _dosageController.text = existing.dosage;
        _instructionsController.text = existing.instructions ?? '';
        _doctorController.text = existing.doctorName ?? '';
        _type = existing.type;
        _startDate = existing.startDate;
        _endDate = existing.endDate;
        _isOngoing = existing.endDate == null;
        final activeReminders = provider.remindersFor(existing.id);
        _reminders = activeReminders
            .map(ReminderDraft.fromReminder)
            .toList(growable: false);
        if (_reminders.isNotEmpty) {
          _regimen = _reminders.first.frequency;
        }
        final stock = provider.stockFor(existing.id);
        if (stock != null) {
          _trackStock = true;
          _stockQtyController.text = _formatNum(stock.quantity);
          _minStockController.text = _formatNum(stock.minQuantity);
          _expiryDate = stock.expiryDate;
        }
      }
    } else if (widget.prefill != null) {
      final p = widget.prefill!;
      _nameController.text = p.name ?? '';
      _dosageController.text = p.dosage ?? '';
      _instructionsController.text = p.instructions ?? '';
      if (p.type != null) _type = p.type!;
      if (p.durationDays != null && p.durationDays! > 0) {
        _isOngoing = false;
        _endDate = AppDateUtils.addDays(_startDate, p.durationDays! - 1);
      }
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _genericController.dispose();
    _dosageController.dispose();
    _instructionsController.dispose();
    _doctorController.dispose();
    _stockQtyController.dispose();
    _minStockController.dispose();
    super.dispose();
  }

  String _formatNum(double value) => value == value.roundToDouble()
      ? value.toInt().toString()
      : value.toString();

  void _markDirty() {
    if (!_isDirty) setState(() => _isDirty = true);
  }

  void _togglePresetTime(String time, bool checked) {
    final next = [..._reminders];
    if (checked) {
      if (!next.any((r) => r.reminderTime == time)) {
        final template = next.isNotEmpty ? next.first : null;
        next.add(
          ReminderDraft(
            reminderTime: time,
            frequency: _regimen,
            daysOfWeek:
                template?.daysOfWeek ??
                (_regimen == ReminderFrequency.weekly
                    ? const [1, 2, 3, 4, 5]
                    : const []),
            intervalDays:
                template?.intervalDays ??
                (_regimen == ReminderFrequency.interval ? 2 : null),
            doseQuantity: template?.doseQuantity ?? 1,
          ),
        );
      }
    } else {
      next.removeWhere((r) => r.reminderTime == time);
    }
    next.sort((a, b) => a.reminderTime.compareTo(b.reminderTime));
    setState(() {
      _reminders = next;
      _isDirty = true;
    });
  }

  void _updateRegimen(ReminderFrequency nextFreq) {
    setState(() {
      _regimen = nextFreq;
      _isDirty = true;
      _reminders = _reminders
          .map(
            (r) => r.copyWith(
              frequency: nextFreq,
              daysOfWeek:
                  nextFreq == ReminderFrequency.weekly && r.daysOfWeek.isEmpty
                  ? const [1, 2, 3, 4, 5]
                  : r.daysOfWeek,
              intervalDays: nextFreq == ReminderFrequency.interval
                  ? (r.intervalDays ?? 2)
                  : null,
              clearIntervalDays: nextFreq != ReminderFrequency.interval,
            ),
          )
          .toList(growable: false);
    });
  }

  Future<bool> _confirmDiscardIfDirty() async {
    if (!_isDirty) return true;
    return showConfirmDialog(
      context,
      title: 'Discard changes?',
      message: 'You have unsaved changes. Leave without saving?',
      confirmLabel: 'Discard',
      cancelLabel: 'Keep editing',
      isDestructive: true,
    );
  }

  Future<void> _pickDate({required bool isStart}) async {
    final initial = isStart ? _startDate : (_endDate ?? _startDate);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _isDirty = true;
      if (isStart) {
        _startDate = AppDateUtils.dateOnly(picked);
        if (_endDate != null && _endDate!.isBefore(_startDate)) {
          _endDate = _startDate;
        }
      } else {
        _endDate = AppDateUtils.dateOnly(picked);
        _isOngoing = false;
      }
    });
  }

  Future<void> _pickExpiryDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _expiryDate ?? DateTime.now().add(const Duration(days: 90)),
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      _isDirty = true;
      _expiryDate = AppDateUtils.dateOnly(picked);
    });
  }

  Future<void> _pickImage(ImageSource source) async {
    final bytes = await context.read<MedicineProvider>().pickMedicineImage(
      source,
    );
    if (!mounted || bytes == null) return;
    setState(() {
      _isDirty = true;
      _newImageBytes = bytes;
      _removeExistingImage = false;
    });
  }

  Future<void> _save() async {
    FocusScope.of(context).unfocus();
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (!_isOngoing && _endDate == null) {
      _showSnack('Please choose an end date or turn on Ongoing.');
      return;
    }
    if (!_isOngoing && _endDate!.isBefore(_startDate)) {
      _showSnack('End date cannot be before the start date.');
      return;
    }

    final seenTimes = <String>{};
    for (final draft in _reminders) {
      if (!seenTimes.add(draft.reminderTime)) {
        _showSnack('Please remove duplicate reminder times.');
        return;
      }
      if (draft.frequency == ReminderFrequency.weekly &&
          draft.daysOfWeek.isEmpty) {
        _showSnack('Pick at least one weekday for weekly reminders.');
        return;
      }
    }

    final provider = context.read<MedicineProvider>();
    final saved = await provider.saveMedicine(
      existingId: _existing?.id,
      previousImagePath: _existing?.imagePath,
      newImageBytes: _newImageBytes,
      removeImage: _removeExistingImage,
      input: MedicineSaveInput(
        name: _nameController.text,
        genericName: _genericController.text,
        dosage: _dosageController.text,
        type: _type,
        startDate: _startDate,
        endDate: _isOngoing ? null : _endDate,
        instructions: _instructionsController.text,
        doctorName: _doctorController.text,
        prescriptionId: _existing?.prescriptionId ?? widget.prescriptionId,
        reminders: _reminders,
        trackStock: _trackStock,
        stockQuantity: double.tryParse(_stockQtyController.text.trim()) ?? 0,
        minStockQuantity: double.tryParse(_minStockController.text.trim()) ?? 5,
        expiryDate: _expiryDate,
      ),
    );
    if (!mounted) return;
    if (saved != null) {
      await context.read<TodayProvider?>()?.refresh();
      if (!mounted) return;
      _allowPop = true;
      _showSnack(widget.isEditing ? 'Medicine updated.' : 'Medicine added.');
      context.go(AppRoutes.medicines);
    } else if (provider.error != null) {
      _showSnack(provider.error!.message);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final provider = context.watch<MedicineProvider>();
    final existingUrl = provider.signedImageUrlFor(_existing?.imagePath);

    return PopScope(
      canPop: _allowPop || !_isDirty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop) return;
        final discard = await _confirmDiscardIfDirty();
        if (discard && context.mounted) {
          setState(() => _allowPop = true);
          context.pop();
        }
      },
      child: Scaffold(
        appBar: AppBar(
          title: Text(
            widget.isEditing ? 'Edit Medication' : 'Add New Medication',
          ),
        ),
        body: SafeArea(
          child: Form(
            key: _formKey,
            onChanged: _markDirty,
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(AppSpacing.md),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 520),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.prescriptionImageUrl != null &&
                          widget.prescriptionImageUrl!.isNotEmpty) ...[
                        AppCard(
                          padding: EdgeInsets.zero,
                          child: ExpansionTile(
                            initiallyExpanded: true,
                            leading: const Icon(Icons.description_outlined),
                            title: const Text('Prescription reference'),
                            children: [
                              SizedBox(
                                height: 200,
                                width: double.infinity,
                                child: InteractiveViewer(
                                  minScale: 1,
                                  maxScale: 4,
                                  child: SignedImage(
                                    signedUrl: widget.prescriptionImageUrl,
                                    fit: BoxFit.contain,
                                    fallbackIcon: Icons.description_outlined,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),
                      ],
                      AppCard(
                        padding: const EdgeInsets.all(AppSpacing.md + 4),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            TextFormField(
                              controller: _nameController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Name',
                                prefixIcon: Icon(Icons.medication_outlined),
                              ),
                              validator: Validators.medicineName,
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _dosageController,
                              decoration: const InputDecoration(
                                labelText: 'Dose (e.g. 500 mg)',
                                prefixIcon: Icon(Icons.scale_outlined),
                              ),
                              validator: (v) => Validators.requiredText(
                                v,
                                fieldName: 'the dosage',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            DropdownButtonFormField<ReminderFrequency>(
                              initialValue: _regimen,
                              decoration: const InputDecoration(
                                labelText: 'Regimen',
                                prefixIcon: Icon(Icons.calendar_today_outlined),
                              ),
                              items: const [
                                DropdownMenuItem(
                                  value: ReminderFrequency.daily,
                                  child: Text('Regularly (Daily)'),
                                ),
                                DropdownMenuItem(
                                  value: ReminderFrequency.weekly,
                                  child: Text('Specific days'),
                                ),
                                DropdownMenuItem(
                                  value: ReminderFrequency.interval,
                                  child: Text('Every N days'),
                                ),
                              ],
                              onChanged: (value) {
                                if (value != null) _updateRegimen(value);
                              },
                            ),
                            const SizedBox(height: AppSpacing.lg),
                            Text(
                              'When do you take this?',
                              style: theme.textTheme.titleMedium,
                              textAlign: TextAlign.center,
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            for (final slot in _presetSlots)
                              CheckboxListTile(
                                value: _reminders.any(
                                  (r) => r.reminderTime == slot.time,
                                ),
                                onChanged: (checked) => _togglePresetTime(
                                  slot.time,
                                  checked ?? false,
                                ),
                                title: Text(slot.label),
                                controlAffinity:
                                    ListTileControlAffinity.leading,
                                contentPadding: EdgeInsets.zero,
                              ),
                            const SizedBox(height: AppSpacing.sm),
                            DropdownButtonFormField<MedicineType>(
                              initialValue: _type,
                              decoration: const InputDecoration(
                                labelText: 'Type',
                                prefixIcon: Icon(Icons.category_outlined),
                              ),
                              items: MedicineType.values
                                  .map(
                                    (t) => DropdownMenuItem(
                                      value: t,
                                      child: Text(t.label),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (value) {
                                if (value == null) return;
                                setState(() {
                                  _type = value;
                                  _isDirty = true;
                                });
                              },
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      AppCard(
                        padding: EdgeInsets.zero,
                        child: ExpansionTile(
                          leading: const Icon(Icons.tune_outlined),
                          title: const Text(
                            'More options (dates, custom times, photo & stock)',
                          ),
                          childrenPadding: const EdgeInsets.fromLTRB(
                            AppSpacing.md,
                            0,
                            AppSpacing.md,
                            AppSpacing.md,
                          ),
                          children: [
                            TextFormField(
                              controller: _genericController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Generic name (optional)',
                                helperText: 'Helps find more accurate drug information.',
                                prefixIcon: Icon(Icons.science_outlined),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.event_outlined),
                              title: const Text('Start date'),
                              subtitle: Text(
                                AppDateUtils.formatShortDate(_startDate),
                              ),
                              onTap: () => _pickDate(isStart: true),
                            ),
                            SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Ongoing course'),
                              subtitle: const Text('No end date'),
                              value: _isOngoing,
                              onChanged: (value) => setState(() {
                                _isOngoing = value;
                                _isDirty = true;
                                if (value) _endDate = null;
                              }),
                            ),
                            if (!_isOngoing)
                              ListTile(
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(
                                  Icons.event_available_outlined,
                                ),
                                title: const Text('End date'),
                                subtitle: Text(
                                  _endDate == null
                                      ? 'Tap to choose'
                                      : AppDateUtils.formatShortDate(_endDate!),
                                ),
                                onTap: () => _pickDate(isStart: false),
                              ),
                            const SizedBox(height: AppSpacing.md),
                            ScheduleEditorWidget(
                              drafts: _reminders,
                              medicineType: _type,
                              instructions: _instructionsController.text,
                              onChanged: (next) => setState(() {
                                _reminders = next;
                                _isDirty = true;
                              }),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _instructionsController,
                              maxLines: 3,
                              decoration: const InputDecoration(
                                labelText: 'Instructions (optional)',
                                hintText: 'e.g. Take after food',
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            TextFormField(
                              controller: _doctorController,
                              textCapitalization: TextCapitalization.words,
                              decoration: const InputDecoration(
                                labelText: 'Doctor name (optional)',
                                prefixIcon: Icon(
                                  Icons.medical_information_outlined,
                                ),
                              ),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            MedicinePhotoSection(
                              newImageBytes: _newImageBytes,
                              existingSignedUrl: existingUrl,
                              removedExisting: _removeExistingImage,
                              isSaving: provider.isSaving,
                              onPick: _pickImage,
                              onRemove: () => setState(() {
                                _newImageBytes = null;
                                _removeExistingImage = true;
                                _isDirty = true;
                              }),
                            ),
                            const SizedBox(height: AppSpacing.md),
                            MedicineStockSection(
                              medicineType: _type,
                              trackStock: _trackStock,
                              stockQtyController: _stockQtyController,
                              minStockController: _minStockController,
                              expiryDate: _expiryDate,
                              onTrackChanged: (value) => setState(() {
                                _trackStock = value;
                                _isDirty = true;
                              }),
                              onPickExpiry: _pickExpiryDate,
                              onClearExpiry: () => setState(() {
                                _expiryDate = null;
                                _isDirty = true;
                              }),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.lg),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: provider.isSaving
                                  ? null
                                  : () => Navigator.of(context).maybePop(),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: AppPrimaryButton(
                              label: 'Save',
                              isBusy: provider.isSaving,
                              onPressed: _save,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.xl),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
