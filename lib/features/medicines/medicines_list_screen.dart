import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/app_components.dart';
import '../../core/widgets/confirm_dialog.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/dose_occurrence.dart';
import '../../models/medicine.dart';
import '../../providers/medicine_provider.dart';
import '../../providers/today_provider.dart';
import 'widgets/medicine_card.dart';

enum _MedFilter {
  all('All'),
  upcoming('Upcoming'),
  taken('Taken'),
  missed('Missed');

  const _MedFilter(this.label);
  final String label;
}

/// My Medicines screen with teal gradient header, search, 2x2 status filters,
/// and medicine cards with remaining-doses progress and edit/delete actions.
class MedicinesListScreen extends StatefulWidget {
  const MedicinesListScreen({super.key});

  @override
  State<MedicinesListScreen> createState() => _MedicinesListScreenState();
}

class _MedicinesListScreenState extends State<MedicinesListScreen> {
  final _searchController = TextEditingController();
  _MedFilter _filter = _MedFilter.all;
  bool _showArchived = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _confirmArchive(Medicine medicine) async {
    final confirmed = await showConfirmDialog(
      context,
      title: 'Archive medicine?',
      message:
          'Archive ${medicine.name} to stop its reminders while keeping past dose history? You can also delete permanently from the detail page.',
      confirmLabel: 'Archive',
    );
    if (!confirmed || !mounted) return;
    final ok = await context.read<MedicineProvider>().archiveMedicine(
      medicine.id,
    );
    if (!mounted) return;
    if (ok) {
      await context.read<TodayProvider?>()?.refresh();
    }
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? '${medicine.name} archived.'
              : context.read<MedicineProvider>().error?.message ??
                    'Could not archive medicine.',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final provider = context.watch<MedicineProvider>();
    final todayOccurrences =
        context.watch<TodayProvider?>()?.todayOccurrences ??
        const <DoseOccurrence>[];

    final statusByMed = <String, DoseStatus>{};
    for (final occ in todayOccurrences) {
      final existing = statusByMed[occ.medicine.id];
      if (existing == null ||
          occ.status == DoseStatus.due ||
          occ.status == DoseStatus.missed) {
        statusByMed[occ.medicine.id] = occ.status;
      }
    }

    final query = provider.searchQuery.toLowerCase();
    final baseList = provider.medicines.where((med) {
      if (_showArchived != med.isArchived) return false;
      if (provider.typeFilter != null && med.type != provider.typeFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final nameMatch = med.name.toLowerCase().contains(query);
        final genericMatch = (med.genericName ?? '').toLowerCase().contains(
          query,
        );
        if (!nameMatch && !genericMatch) return false;
      }
      if (!_showArchived && _filter != _MedFilter.all) {
        final st = statusByMed[med.id];
        return switch (_filter) {
          _MedFilter.all => true,
          _MedFilter.upcoming =>
            st == DoseStatus.upcoming || st == DoseStatus.due,
          _MedFilter.taken => st == DoseStatus.taken,
          _MedFilter.missed => st == DoseStatus.missed,
        };
      }
      return true;
    }).toList();

    final activeCount = provider.medicines.where((m) => !m.isArchived).length;

    return Scaffold(
      body: SafeArea(
        child: Builder(
          builder: (context) {
            if (provider.isLoading && provider.medicines.isEmpty) {
              return const LoadingView(message: 'Loading medicines...');
            }
            if (provider.error != null && provider.medicines.isEmpty) {
              return ErrorView(
                message: provider.error!.message,
                onRetry: provider.loadAll,
              );
            }

            return RefreshIndicator(
              onRefresh: provider.loadAll,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(
                  AppSpacing.md,
                  AppSpacing.sm + 4,
                  AppSpacing.md,
                  AppSpacing.xl,
                ),
                children: [
                  AppGradientHeader(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'My Medicines',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 22,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.medication_outlined,
                                    color: Colors.white70,
                                    size: 16,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '$activeCount medicine(s) total',
                                    style: const TextStyle(
                                      color: Colors.white70,
                                      fontSize: 14,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: Colors.white,
                            foregroundColor: AppColors.primary,
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpacing.md,
                              vertical: AppSpacing.sm,
                            ),
                          ),
                          onPressed: () => context.push(AppRoutes.addMedicine),
                          icon: const Icon(Icons.add, size: 18),
                          label: const Text('Add Medicine'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  TextField(
                    controller: _searchController,
                    onChanged: provider.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Search medicines...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: provider.searchQuery.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Clear search',
                              icon: const Icon(Icons.clear),
                              onPressed: () {
                                _searchController.clear();
                                provider.setSearchQuery('');
                              },
                            ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (!_showArchived) ...[
                    Row(
                      children: [
                        Expanded(
                          child: AppFilterChip(
                            label: _MedFilter.all.label,
                            selected: _filter == _MedFilter.all,
                            onTap: () =>
                                setState(() => _filter = _MedFilter.all),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppFilterChip(
                            label: _MedFilter.upcoming.label,
                            selected: _filter == _MedFilter.upcoming,
                            onTap: () =>
                                setState(() => _filter = _MedFilter.upcoming),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: AppFilterChip(
                            label: _MedFilter.taken.label,
                            selected: _filter == _MedFilter.taken,
                            onTap: () =>
                                setState(() => _filter = _MedFilter.taken),
                          ),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: AppFilterChip(
                            label: _MedFilter.missed.label,
                            selected: _filter == _MedFilter.missed,
                            onTap: () =>
                                setState(() => _filter = _MedFilter.missed),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                  ],
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        FilterChip(
                          label: const Text('Archived'),
                          selected: _showArchived,
                          onSelected: (v) => setState(() => _showArchived = v),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ActionChip(
                          avatar: Icon(
                            Icons.description_outlined,
                            size: 18,
                            color: scheme.primary,
                          ),
                          label: const Text('Prescriptions'),
                          onPressed: () =>
                              context.push(AppRoutes.prescriptions),
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        ActionChip(
                          avatar: Icon(
                            Icons.inventory_2_outlined,
                            size: 18,
                            color: scheme.primary,
                          ),
                          label: const Text('Stock & expiry'),
                          onPressed: () => context.push(AppRoutes.stockAlerts),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (baseList.isEmpty)
                    EmptyView(
                      icon: Icons.medication_outlined,
                      title: _showArchived
                          ? 'No archived medicines'
                          : 'No medicines found',
                      description: _showArchived
                          ? 'Archived medicines keep their history here.'
                          : 'Tap "Add Medicine" above to add your first medicine.',
                      actionLabel: _showArchived ? null : 'Add Medicine',
                      onAction: _showArchived
                          ? null
                          : () => context.push(AppRoutes.addMedicine),
                    )
                  else
                    for (final med in baseList) ...[
                      MedicineCard(
                        medicine: med,
                        reminders: provider.remindersFor(med.id),
                        stock: provider.stockFor(med.id),
                        signedImageUrl: provider.signedImageUrlFor(
                          med.imagePath,
                        ),
                        todayStatus: statusByMed[med.id],
                        onTap: () =>
                            context.push(AppRoutes.medicineDetail(med.id)),
                        onEdit: () =>
                            context.push(AppRoutes.editMedicine(med.id)),
                        onDelete: med.isArchived
                            ? null
                            : () => _confirmArchive(med),
                      ),
                      const SizedBox(height: AppSpacing.sm + 4),
                    ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
