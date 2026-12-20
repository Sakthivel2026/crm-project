import 'package:flutter/material.dart';

import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../../domain/entities/lead_enums.dart';

class LeadsFilterBar extends StatelessWidget {
  const LeadsFilterBar({
    super.key,
    required this.searchController,
    required this.searchQuery,
    required this.selectedStatus,
    required this.selectedPriority,
    this.selectedSort = LeadSortOption.newestFirst,
    this.isUpdatingResults = false,
    required this.onSearchChanged,
    this.onSearchSubmitted,
    required this.onClearSearch,
    required this.onStatusSelected,
    required this.onPrioritySelected,
    this.onSortSelected,
    this.onClearAllFilters,
  });

  final TextEditingController searchController;
  final String searchQuery;
  final LeadStatus? selectedStatus;
  final LeadPriority? selectedPriority;
  final LeadSortOption selectedSort;
  final bool isUpdatingResults;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback? onSearchSubmitted;
  final VoidCallback onClearSearch;
  final ValueChanged<LeadStatus?> onStatusSelected;
  final ValueChanged<LeadPriority?> onPrioritySelected;
  final ValueChanged<LeadSortOption>? onSortSelected;
  final VoidCallback? onClearAllFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final trimmedSearch = searchQuery.trim();
    final hasAnyActiveFilter =
        trimmedSearch.isNotEmpty ||
        selectedStatus != null ||
        selectedPriority != null;

    return Container(
      decoration: const BoxDecoration(
        color: AppColors.white,
        border: Border(bottom: BorderSide(color: AppColors.slate200)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              AppSpacing.md,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                AppTextField(
                  controller: searchController,
                  labelText: 'Search leads',
                  hintText: 'Name, phone, company, or email',
                  prefixIcon: Icons.search_rounded,
                  textInputAction: TextInputAction.search,
                  onChanged: onSearchChanged,
                  onFieldSubmitted: (_) => onSearchSubmitted?.call(),
                  suffixIcon: searchQuery.isNotEmpty
                      ? IconButton(
                          tooltip: 'Clear search',
                          onPressed: onClearSearch,
                          icon: const Icon(Icons.close_rounded),
                        )
                      : null,
                ),
                const SizedBox(height: AppSpacing.md),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterChipItem(
                        label: 'All',
                        selected: selectedStatus == null,
                        onSelected: () => onStatusSelected(null),
                      ),
                      for (final status in LeadStatus.values) ...[
                        const SizedBox(width: AppSpacing.sm),
                        _FilterChipItem(
                          label: status.label,
                          selected: selectedStatus == status,
                          onSelected: () => onStatusSelected(status),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Text(
                      'Priority:',
                      style: theme.textTheme.labelMedium?.copyWith(
                        color: AppColors.slate600,
                      ),
                    ),
                    const SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _FilterChipItem(
                              label: 'All',
                              selected: selectedPriority == null,
                              compact: true,
                              onSelected: () => onPrioritySelected(null),
                            ),
                            for (final priority in LeadPriority.values) ...[
                              const SizedBox(width: AppSpacing.sm),
                              _FilterChipItem(
                                label: priority.label,
                                selected: selectedPriority == priority,
                                compact: true,
                                onSelected: () => onPrioritySelected(priority),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                _SortAndActiveFiltersRow(
                  selectedSort: selectedSort,
                  trimmedSearch: trimmedSearch,
                  selectedStatus: selectedStatus,
                  selectedPriority: selectedPriority,
                  hasAnyActiveFilter: hasAnyActiveFilter,
                  onSortSelected: onSortSelected,
                  onClearSearch: onClearSearch,
                  onClearStatus: () => onStatusSelected(null),
                  onClearPriority: () => onPrioritySelected(null),
                  onClearAllFilters: onClearAllFilters,
                ),
              ],
            ),
          ),
          if (isUpdatingResults)
            const LinearProgressIndicator(
              key: Key('leads-updating-indicator'),
              minHeight: 2,
            ),
        ],
      ),
    );
  }
}

class _SortAndActiveFiltersRow extends StatelessWidget {
  const _SortAndActiveFiltersRow({
    required this.selectedSort,
    required this.trimmedSearch,
    required this.selectedStatus,
    required this.selectedPriority,
    required this.hasAnyActiveFilter,
    required this.onSortSelected,
    required this.onClearSearch,
    required this.onClearStatus,
    required this.onClearPriority,
    required this.onClearAllFilters,
  });

  final LeadSortOption selectedSort;
  final String trimmedSearch;
  final LeadStatus? selectedStatus;
  final LeadPriority? selectedPriority;
  final bool hasAnyActiveFilter;
  final ValueChanged<LeadSortOption>? onSortSelected;
  final VoidCallback onClearSearch;
  final VoidCallback onClearStatus;
  final VoidCallback onClearPriority;
  final VoidCallback? onClearAllFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: double.infinity,
          child: Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: AppSpacing.sm,
            runSpacing: AppSpacing.xs,
            children: [
              PopupMenuButton<LeadSortOption>(
                key: const Key('leads-sort-menu-button'),
                initialValue: selectedSort,
                onSelected: onSortSelected,
                itemBuilder: (context) {
                  return LeadSortOption.values
                      .map(
                        (option) => PopupMenuItem<LeadSortOption>(
                          value: option,
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_rounded,
                                size: 16,
                                color: option == selectedSort
                                    ? AppColors.employeePrimary
                                    : Colors.transparent,
                              ),
                              const SizedBox(width: AppSpacing.xs),
                              Text(option.label),
                            ],
                          ),
                        ),
                      )
                      .toList(growable: false);
                },
                child: Container(
                  key: const Key('leads-sort-indicator'),
                  padding: const EdgeInsets.symmetric(
                    horizontal: AppSpacing.sm,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.slate50,
                    borderRadius: BorderRadius.circular(AppRadius.pill),
                    border: Border.all(color: AppColors.slate200),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.sort_rounded,
                        size: 14,
                        color: AppColors.slate600,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Sort: ${selectedSort.label}',
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: AppColors.slate600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (hasAnyActiveFilter && onClearAllFilters != null)
                TextButton(
                  key: const Key('leads-clear-all-filters-button'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.sm,
                    ),
                    minimumSize: const Size(0, 30),
                  ),
                  onPressed: onClearAllFilters,
                  child: const Text('Clear all'),
                ),
            ],
          ),
        ),
        if (hasAnyActiveFilter) ...[
          const SizedBox(height: AppSpacing.xs),
          Wrap(
            key: const Key('leads-active-filters-bar'),
            spacing: AppSpacing.xs,
            runSpacing: AppSpacing.xs,
            children: [
              if (trimmedSearch.isNotEmpty)
                _ActiveFilterTag(
                  key: const Key('active-filter-search'),
                  label: 'Search: "$trimmedSearch"',
                  onRemove: onClearSearch,
                ),
              if (selectedStatus != null)
                _ActiveFilterTag(
                  key: const Key('active-filter-status'),
                  label: 'Status: ${selectedStatus!.label}',
                  onRemove: onClearStatus,
                ),
              if (selectedPriority != null)
                _ActiveFilterTag(
                  key: const Key('active-filter-priority'),
                  label: 'Priority: ${selectedPriority!.label}',
                  onRemove: onClearPriority,
                ),
            ],
          ),
        ],
      ],
    );
  }
}

class _ActiveFilterTag extends StatelessWidget {
  const _ActiveFilterTag({
    super.key,
    required this.label,
    required this.onRemove,
  });

  final String label;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return InputChip(
      label: Text(
        label,
        style: theme.textTheme.labelSmall?.copyWith(
          color: AppColors.employeePrimaryDark,
          fontWeight: FontWeight.w600,
        ),
      ),
      deleteIcon: const Icon(
        Icons.cancel_outlined,
        size: 14,
        color: AppColors.employeePrimaryDark,
      ),
      onDeleted: onRemove,
      visualDensity: VisualDensity.compact,
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      backgroundColor: AppColors.softBlueSurface,
      side: BorderSide(
        color: AppColors.employeePrimary.withValues(alpha: 0.25),
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
    );
  }
}

class _FilterChipItem extends StatelessWidget {
  const _FilterChipItem({
    required this.label,
    required this.selected,
    required this.onSelected,
    this.compact = false,
  });

  final String label;
  final bool selected;
  final VoidCallback onSelected;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ChoiceChip(
      label: Text(
        label,
        style: theme.textTheme.labelMedium?.copyWith(
          color: selected ? AppColors.employeePrimary : AppColors.slate600,
          fontSize: compact ? 12 : 13,
        ),
      ),
      selected: selected,
      showCheckmark: false,
      visualDensity: compact ? VisualDensity.compact : VisualDensity.standard,
      selectedColor: AppColors.softBlueSurface,
      backgroundColor: AppColors.slate50,
      side: BorderSide(
        color: selected ? AppColors.employeePrimary : AppColors.slate200,
      ),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      onSelected: (_) => onSelected(),
    );
  }
}
