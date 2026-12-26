import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:provider/provider.dart';

import '../../core/router/app_router.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/empty_view.dart';
import '../../core/widgets/error_view.dart';
import '../../core/widgets/loading_view.dart';
import '../../models/medicine.dart';
import '../../providers/medicine_provider.dart';
import 'widgets/medicine_card.dart';

/// Displays medicines organized by course status with search and type filter.
class MedicinesListScreen extends StatefulWidget {
  const MedicinesListScreen({super.key});

  @override
  State<MedicinesListScreen> createState() => _MedicinesListScreenState();
}

class _MedicinesListScreenState extends State<MedicinesListScreen> {
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MedicineProvider>();

    return DefaultTabController(
      length: MedicineCourseStatus.values.length,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('My Medicines'),
          actions: [
            IconButton(
              tooltip: 'Prescriptions',
              icon: const Icon(Icons.description_outlined),
              onPressed: () => context.push(AppRoutes.prescriptions),
            ),
            IconButton(
              tooltip: 'Stock & expiry',
              icon: const Icon(Icons.inventory_2_outlined),
              onPressed: () => context.push(AppRoutes.stockAlerts),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            tabs: MedicineCourseStatus.values
                .map((status) => Tab(text: status.label))
                .toList(),
          ),
        ),
        floatingActionButton: FloatingActionButton.extended(
          onPressed: () => context.push(AppRoutes.addMedicine),
          icon: const Icon(Icons.add),
          label: const Text('Add medicine'),
        ),
        body: Builder(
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

            return Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.md,
                    AppSpacing.sm,
                  ),
                  child: TextField(
                    controller: _searchController,
                    onChanged: provider.setSearchQuery,
                    decoration: InputDecoration(
                      hintText: 'Search medicines',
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
                ),
                SizedBox(
                  height: 48,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.md,
                    ),
                    children: [
                      Padding(
                        padding: const EdgeInsets.only(right: AppSpacing.sm),
                        child: ChoiceChip(
                          label: const Text('All types'),
                          selected: provider.typeFilter == null,
                          onSelected: (_) => provider.setTypeFilter(null),
                        ),
                      ),
                      for (final type in MedicineType.values)
                        Padding(
                          padding: const EdgeInsets.only(right: AppSpacing.sm),
                          child: ChoiceChip(
                            label: Text(type.label),
                            selected: provider.typeFilter == type,
                            onSelected: (selected) =>
                                provider.setTypeFilter(selected ? type : null),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.xs),
                Expanded(
                  child: TabBarView(
                    children: [
                      for (final status in MedicineCourseStatus.values)
                        _MedicineStatusTab(status: status),
                    ],
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MedicineStatusTab extends StatelessWidget {
  const _MedicineStatusTab({required this.status});

  final MedicineCourseStatus status;

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<MedicineProvider>();
    final items = provider.filteredByStatus(status);

    return RefreshIndicator(
      onRefresh: provider.loadAll,
      child: items.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                const SizedBox(height: 64),
                EmptyView(
                  icon: Icons.medication_outlined,
                  title: 'No ${status.label.toLowerCase()} medicines',
                  description: status == MedicineCourseStatus.active
                      ? 'Tap "Add medicine" to create your first medicine and schedule.'
                      : 'Nothing matches your current view or filter.',
                  actionLabel: status == MedicineCourseStatus.active
                      ? 'Add medicine'
                      : null,
                  onAction: status == MedicineCourseStatus.active
                      ? () => context.push(AppRoutes.addMedicine)
                      : null,
                ),
              ],
            )
          : ListView.separated(
              padding: const EdgeInsets.fromLTRB(
                AppSpacing.md,
                AppSpacing.sm,
                AppSpacing.md,
                96,
              ),
              itemCount: items.length,
              separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
              itemBuilder: (context, index) {
                final med = items[index];
                return MedicineCard(
                  medicine: med,
                  reminders: provider.remindersFor(med.id),
                  stock: provider.stockFor(med.id),
                  signedImageUrl: provider.signedImageUrlFor(med.imagePath),
                  onTap: () => context.push(AppRoutes.medicineDetail(med.id)),
                );
              },
            ),
    );
  }
}
