import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../app/router/route_names.dart';
import '../../../../../core/theme/app_colors.dart';
import '../../../../../core/theme/app_spacing.dart';
import '../../../../../core/widgets/widgets.dart';
import '../providers/leads_list_provider.dart';
import '../widgets/lead_list_card.dart';
import '../widgets/leads_filter_bar.dart';

class EmployeeLeadsScreen extends ConsumerStatefulWidget {
  const EmployeeLeadsScreen({super.key});

  @override
  ConsumerState<EmployeeLeadsScreen> createState() =>
      _EmployeeLeadsScreenState();
}

class _EmployeeLeadsScreenState extends ConsumerState<EmployeeLeadsScreen> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = ScrollController();

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    Future.microtask(() {
      if (!mounted) return;
      ref.read(leadsListProvider.notifier).loadInitial();
    });
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      ref.read(leadsListProvider.notifier).loadMore();
    }
  }

  void _handleClearSearch() {
    _searchController.clear();
    ref.read(leadsListProvider.notifier).clearSearch();
  }

  void _handleClearFilters() {
    _searchController.clear();
    ref.read(leadsListProvider.notifier).clearFilters();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(leadsListProvider);
    final notifier = ref.read(leadsListProvider.notifier);
    final theme = Theme.of(context);

    if (_searchController.text != state.searchQuery &&
        state.searchQuery.isEmpty) {
      _searchController.clear();
    }

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            const Text('My Leads'),
            if (state.totalCount != null) ...[
              const SizedBox(width: AppSpacing.sm),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppSpacing.sm,
                  vertical: 2,
                ),
                decoration: BoxDecoration(
                  color: AppColors.softBlueSurface,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  '${state.totalCount}',
                  style: theme.textTheme.labelMedium?.copyWith(
                    color: AppColors.employeePrimary,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh Leads',
            onPressed:
                state.status == LeadsListStatus.loading || state.isRefreshing
                ? null
                : () => notifier.refresh(),
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: Column(
          children: [
            LeadsFilterBar(
              searchController: _searchController,
              searchQuery: state.searchQuery,
              selectedStatus: state.selectedStatus,
              selectedPriority: state.selectedPriority,
              selectedSort: state.selectedSort,
              isUpdatingResults: state.isUpdatingResults,
              onSearchChanged: notifier.setSearchQuery,
              onSearchSubmitted: notifier.submitSearchNow,
              onClearSearch: _handleClearSearch,
              onStatusSelected: notifier.setStatusFilter,
              onPrioritySelected: notifier.setPriorityFilter,
              onSortSelected: notifier.setSortOption,
              onClearAllFilters: _handleClearFilters,
            ),
            Expanded(child: _buildContent(context, state, notifier)),
          ],
        ),
      ),
    );
  }

  Widget _buildContent(
    BuildContext context,
    LeadsListState state,
    LeadsListNotifier notifier,
  ) {
    switch (state.status) {
      case LeadsListStatus.initial:
      case LeadsListStatus.loading:
        return const AppLoadingView(message: 'Loading leads...');
      case LeadsListStatus.error:
        return AppErrorView(
          title: 'Unable to load leads',
          message: state.errorMessage ?? 'Please check your connection.',
          onRetry: () => notifier.retry(),
        );
      case LeadsListStatus.empty:
        return RefreshIndicator(
          onRefresh: () => notifier.refresh(),
          child: CustomScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            slivers: [
              SliverFillRemaining(
                hasScrollBody: false,
                child: state.hasActiveFilters
                    ? AppEmptyView(
                        icon: Icons.filter_list_off_rounded,
                        title: 'No matching leads',
                        subtitle:
                            'No leads match your current search or filters.',
                        actionLabel: 'Clear Filters',
                        onAction: _handleClearFilters,
                      )
                    : AppEmptyView(
                        icon: Icons.people_outline_rounded,
                        title: 'No leads assigned yet',
                        subtitle: 'Assigned leads will appear here.',
                        actionLabel: 'Refresh',
                        onAction: () => notifier.refresh(),
                      ),
              ),
            ],
          ),
        );
      case LeadsListStatus.loaded:
        final showFooter =
            state.isLoadingMore || state.loadMoreErrorMessage != null;
        return RefreshIndicator(
          onRefresh: () => notifier.refresh(),
          child: Column(
            children: [
              if (state.refreshErrorMessage != null)
                Material(
                  color: AppColors.statusOverdueBg,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppSpacing.lg,
                      vertical: AppSpacing.sm,
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 16,
                          color: AppColors.error,
                        ),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            state.refreshErrorMessage!,
                            style: Theme.of(context).textTheme.bodySmall
                                ?.copyWith(color: AppColors.error),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              Expanded(
                child: ListView.separated(
                  controller: _scrollController,
                  keyboardDismissBehavior:
                      ScrollViewKeyboardDismissBehavior.onDrag,
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(AppSpacing.lg),
                  itemCount: state.leads.length + (showFooter ? 1 : 0),
                  separatorBuilder: (_, _) =>
                      const SizedBox(height: AppSpacing.md),
                  itemBuilder: (context, index) {
                    if (index >= state.leads.length) {
                      return _PaginationFooter(
                        isLoadingMore: state.isLoadingMore,
                        errorMessage: state.loadMoreErrorMessage,
                        onRetry: () => notifier.loadMore(),
                      );
                    }

                    final lead = state.leads[index];
                    return LeadListCard(
                      lead: lead,
                      onTap: () =>
                          context.push(RoutePaths.employeeLeadDetail(lead.id)),
                    );
                  },
                ),
              ),
            ],
          ),
        );
    }
  }
}

class _PaginationFooter extends StatelessWidget {
  const _PaginationFooter({
    required this.isLoadingMore,
    required this.errorMessage,
    required this.onRetry,
  });

  final bool isLoadingMore;
  final String? errorMessage;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    if (isLoadingMore) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: AppSpacing.lg),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: CircularProgressIndicator(strokeWidth: 2.5),
          ),
        ),
      );
    }

    if (errorMessage != null) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: AppSpacing.md),
        child: Center(
          child: Column(
            children: [
              Text(
                errorMessage!,
                style: Theme.of(context).textTheme.bodySmall
                    ?.copyWith(color: AppColors.error),
                textAlign: TextAlign.center,
              ),
              TextButton(onPressed: onRetry, child: const Text('Retry')),
            ],
          ),
        ),
      );
    }

    return const SizedBox.shrink();
  }
}
