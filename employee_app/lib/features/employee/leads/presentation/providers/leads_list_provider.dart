import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/error/app_exception.dart';
import '../../../../../core/network/cancellation_token.dart';
import '../../../../auth/presentation/providers/auth_session_provider.dart';
import '../../../follow_ups/domain/entities/follow_up_entity.dart';
import '../../data/models/lead_socket_event.dart';
import '../../domain/entities/lead_entity.dart';
import '../../domain/entities/lead_enums.dart';
import '../../domain/entities/paginated_leads_result.dart';
import '../../domain/repositories/leads_repository.dart';
import '../../domain/usecases/get_leads_usecase.dart';
import 'leads_providers.dart';
import 'leads_realtime_sync_provider.dart';

enum LeadsListStatus { initial, loading, loaded, empty, error }

class LeadsListState {
  const LeadsListState({
    this.status = LeadsListStatus.initial,
    this.leads = const [],
    this.pagination,
    this.searchQuery = '',
    this.selectedStatus,
    this.selectedPriority,
    this.selectedSort = LeadSortOption.newestFirst,
    this.isRefreshing = false,
    this.isUpdatingResults = false,
    this.isLoadingMore = false,
    this.errorMessage,
    this.loadMoreErrorMessage,
    this.refreshErrorMessage,
  });

  final LeadsListStatus status;
  final List<LeadEntity> leads;
  final PaginationMeta? pagination;
  final String searchQuery;
  final LeadStatus? selectedStatus;
  final LeadPriority? selectedPriority;
  final LeadSortOption selectedSort;
  final bool isRefreshing;
  final bool isUpdatingResults;
  final bool isLoadingMore;
  final String? errorMessage;
  final String? loadMoreErrorMessage;
  final String? refreshErrorMessage;

  int get activeFilterCount =>
      (searchQuery.trim().isNotEmpty ? 1 : 0) +
      (selectedStatus != null ? 1 : 0) +
      (selectedPriority != null ? 1 : 0);

  bool get hasActiveFilters => activeFilterCount > 0;

  bool get hasNextPage => pagination?.hasNextPage ?? false;
  int get currentPage => pagination?.page ?? 0;
  int? get totalCount => pagination?.total;

  LeadsListState copyWith({
    LeadsListStatus? status,
    List<LeadEntity>? leads,
    PaginationMeta? pagination,
    bool clearPagination = false,
    String? searchQuery,
    LeadStatus? selectedStatus,
    bool clearSelectedStatus = false,
    LeadPriority? selectedPriority,
    bool clearSelectedPriority = false,
    LeadSortOption? selectedSort,
    bool? isRefreshing,
    bool? isUpdatingResults,
    bool? isLoadingMore,
    String? errorMessage,
    bool clearError = false,
    String? loadMoreErrorMessage,
    bool clearLoadMoreError = false,
    String? refreshErrorMessage,
    bool clearRefreshError = false,
  }) {
    return LeadsListState(
      status: status ?? this.status,
      leads: leads ?? this.leads,
      pagination: clearPagination ? null : (pagination ?? this.pagination),
      searchQuery: searchQuery ?? this.searchQuery,
      selectedStatus: clearSelectedStatus
          ? null
          : (selectedStatus ?? this.selectedStatus),
      selectedPriority: clearSelectedPriority
          ? null
          : (selectedPriority ?? this.selectedPriority),
      selectedSort: selectedSort ?? this.selectedSort,
      isRefreshing: isRefreshing ?? this.isRefreshing,
      isUpdatingResults: isUpdatingResults ?? this.isUpdatingResults,
      isLoadingMore: isLoadingMore ?? this.isLoadingMore,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      loadMoreErrorMessage: clearLoadMoreError
          ? null
          : (loadMoreErrorMessage ?? this.loadMoreErrorMessage),
      refreshErrorMessage: clearRefreshError
          ? null
          : (refreshErrorMessage ?? this.refreshErrorMessage),
    );
  }
}

final leadsListProvider = NotifierProvider<LeadsListNotifier, LeadsListState>(
  LeadsListNotifier.new,
);

class LeadsListNotifier extends Notifier<LeadsListState> {
  static const int pageSize = 20;
  static const Duration searchDebounceDuration = Duration(milliseconds: 350);

  GetLeadsUseCase get _getLeads => ref.read(getLeadsUseCaseProvider);

  Timer? _searchDebounce;
  CancellationToken? _activeFirstPageCancellation;
  CancellationToken? _activeLoadMoreCancellation;
  StreamSubscription<LeadsRealtimeSignal>? _realtimeSubscription;
  int _requestGeneration = 0;
  String? _inFlightFirstPageKey;
  String? _lastCompletedQueryKey;

  @override
  LeadsListState build() {
    final realtimeService = ref.read(leadsRealtimeSyncProvider);
    _realtimeSubscription?.cancel();
    _realtimeSubscription = realtimeService.signals.listen(
      _handleRealtimeSignal,
    );

    ref.listen<AuthSessionState>(authSessionProvider, (previous, next) {
      final loggedOut =
          (previous?.isAuthenticated ?? false) && !next.isAuthenticated;
      final switchedUser =
          previous?.user?.id != null &&
          next.user?.id != null &&
          previous!.user!.id != next.user!.id;
      if (loggedOut || switchedUser) {
        _resetOnAuthChange();
      }
    });

    ref.onDispose(() {
      _searchDebounce?.cancel();
      _activeFirstPageCancellation?.cancel('Provider disposed');
      _activeLoadMoreCancellation?.cancel('Provider disposed');
      unawaited(_realtimeSubscription?.cancel());
      _realtimeSubscription = null;
    });
    return const LeadsListState();
  }

  void _resetOnAuthChange() {
    _searchDebounce?.cancel();
    _activeFirstPageCancellation?.cancel('Auth session changed');
    _activeLoadMoreCancellation?.cancel('Auth session changed');
    _requestGeneration++;
    _inFlightFirstPageKey = null;
    _lastCompletedQueryKey = null;
    state = const LeadsListState();
  }

  Future<void> loadInitial() async {
    if (state.status != LeadsListStatus.initial &&
        state.status != LeadsListStatus.error) {
      return;
    }
    await _fetchFirstPage();
  }

  Future<void> retry() async {
    _searchDebounce?.cancel();
    await _fetchFirstPage(force: true);
  }

  Future<void> refresh() async {
    if (state.isRefreshing) {
      return;
    }
    _searchDebounce?.cancel();
    await _fetchFirstPage(isRefresh: true, force: true);
  }

  void setSearchQuery(String query) {
    if (query == state.searchQuery) {
      return;
    }

    state = state.copyWith(
      searchQuery: query,
      clearError: true,
      clearLoadMoreError: true,
      clearRefreshError: true,
    );

    _searchDebounce?.cancel();
    _searchDebounce = Timer(searchDebounceDuration, () {
      if (!ref.mounted) return;
      final nextKey = _queryKeyForCurrentState();
      if (nextKey == _lastCompletedQueryKey &&
          state.status != LeadsListStatus.error) {
        return;
      }
      unawaited(_fetchFirstPage());
    });
  }

  Future<void> submitSearchNow() async {
    _searchDebounce?.cancel();
    final nextKey = _queryKeyForCurrentState();
    if (nextKey == _lastCompletedQueryKey &&
        state.status != LeadsListStatus.error &&
        _inFlightFirstPageKey == null) {
      return;
    }
    await _fetchFirstPage(force: true);
  }

  Future<void> clearSearch() async {
    _searchDebounce?.cancel();
    if (state.searchQuery.isEmpty) {
      return;
    }
    final hadBlankOnly = state.searchQuery.trim().isEmpty;
    state = state.copyWith(
      searchQuery: '',
      clearError: true,
      clearLoadMoreError: true,
      clearRefreshError: true,
    );
    if (hadBlankOnly &&
        _lastCompletedQueryKey == _queryKeyForCurrentState() &&
        state.status != LeadsListStatus.error) {
      return;
    }
    await _fetchFirstPage(force: true);
  }

  Future<void> setStatusFilter(LeadStatus? status) async {
    if (status == state.selectedStatus) {
      return;
    }
    _searchDebounce?.cancel();
    state = state.copyWith(
      selectedStatus: status,
      clearSelectedStatus: status == null,
      clearPagination: true,
      clearError: true,
      clearLoadMoreError: true,
      clearRefreshError: true,
    );
    await _fetchFirstPage(force: true);
  }

  Future<void> setPriorityFilter(LeadPriority? priority) async {
    if (priority == state.selectedPriority) {
      return;
    }
    _searchDebounce?.cancel();
    state = state.copyWith(
      selectedPriority: priority,
      clearSelectedPriority: priority == null,
      clearPagination: true,
      clearError: true,
      clearLoadMoreError: true,
      clearRefreshError: true,
    );
    await _fetchFirstPage(force: true);
  }

  Future<void> setSortOption(LeadSortOption sortOption) async {
    if (sortOption == state.selectedSort) {
      return;
    }
    _searchDebounce?.cancel();
    state = state.copyWith(
      selectedSort: sortOption,
      clearPagination: true,
      clearError: true,
      clearLoadMoreError: true,
      clearRefreshError: true,
    );
    await _fetchFirstPage(force: true);
  }

  Future<void> clearFilters() async {
    _searchDebounce?.cancel();
    if (!state.hasActiveFilters && state.searchQuery.isEmpty) {
      await _fetchFirstPage(force: true);
      return;
    }
    state = state.copyWith(
      searchQuery: '',
      clearSelectedStatus: true,
      clearSelectedPriority: true,
      clearPagination: true,
      clearError: true,
      clearLoadMoreError: true,
      clearRefreshError: true,
    );
    await _fetchFirstPage(force: true);
  }

  Future<void> loadMore() async {
    if (state.status != LeadsListStatus.loaded ||
        state.isLoadingMore ||
        state.isRefreshing ||
        state.isUpdatingResults ||
        !state.hasNextPage) {
      return;
    }

    final nextPage = state.currentPage + 1;
    final generation = _requestGeneration;
    _activeLoadMoreCancellation?.cancel('Superseded by newer page request');
    final cancelToken = CancellationToken();
    _activeLoadMoreCancellation = cancelToken;

    state = state.copyWith(isLoadingMore: true, clearLoadMoreError: true);

    try {
      final result = await _getLeads(
        _buildParams(page: nextPage, cancelToken: cancelToken),
      );
      if (!ref.mounted ||
          generation != _requestGeneration ||
          cancelToken.isCancelled) {
        return;
      }

      final existingIds = state.leads.map((lead) => lead.id).toSet();
      final appendedLeads = result.leads
          .where((lead) => !existingIds.contains(lead.id))
          .toList();

      state = state.copyWith(
        status: LeadsListStatus.loaded,
        leads: [...state.leads, ...appendedLeads],
        pagination: result.pagination,
        isLoadingMore: false,
        clearLoadMoreError: true,
      );
    } on RequestCancelledException {
      return;
    } on AppException catch (e) {
      if (!ref.mounted || generation != _requestGeneration) {
        return;
      }
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreErrorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted || generation != _requestGeneration) {
        return;
      }
      state = state.copyWith(
        isLoadingMore: false,
        loadMoreErrorMessage: 'Unable to load more leads. Please try again.',
      );
    }
  }

  GetLeadsParams _buildParams({
    required int page,
    CancellationToken? cancelToken,
  }) {
    return GetLeadsParams(
      page: page,
      limit: pageSize,
      search: state.searchQuery,
      status: state.selectedStatus,
      priority: state.selectedPriority,
      cancelToken: cancelToken,
    );
  }

  String _queryKeyForCurrentState() {
    return '${state.searchQuery.trim()}|${state.selectedStatus?.apiValue ?? ''}|${state.selectedPriority?.apiValue ?? ''}|${state.selectedSort.name}';
  }

  Future<void> _fetchFirstPage({
    bool isRefresh = false,
    bool force = false,
  }) async {
    final queryKey = _queryKeyForCurrentState();
    if (!force && _inFlightFirstPageKey == queryKey) {
      return;
    }

    _activeFirstPageCancellation?.cancel('Superseded by newer leads request');
    _activeLoadMoreCancellation?.cancel('Reset to page 1');

    final cancelToken = CancellationToken();
    _activeFirstPageCancellation = cancelToken;

    final generation = ++_requestGeneration;
    _inFlightFirstPageKey = queryKey;

    if (isRefresh && state.leads.isNotEmpty) {
      state = state.copyWith(
        isRefreshing: true,
        isUpdatingResults: false,
        isLoadingMore: false,
        clearLoadMoreError: true,
        clearRefreshError: true,
      );
    } else if (state.leads.isNotEmpty &&
        state.status == LeadsListStatus.loaded) {
      state = state.copyWith(
        isUpdatingResults: true,
        isRefreshing: false,
        isLoadingMore: false,
        clearError: true,
        clearLoadMoreError: true,
        clearRefreshError: true,
      );
    } else {
      state = state.copyWith(
        status: LeadsListStatus.loading,
        isRefreshing: isRefresh,
        isUpdatingResults: false,
        isLoadingMore: false,
        clearError: true,
        clearLoadMoreError: true,
        clearRefreshError: true,
      );
    }

    try {
      final result = await _getLeads(
        _buildParams(page: 1, cancelToken: cancelToken),
      );
      if (!ref.mounted ||
          generation != _requestGeneration ||
          cancelToken.isCancelled) {
        return;
      }

      _lastCompletedQueryKey = queryKey;
      final deduped = _deduplicateLeads(result.leads);
      state = state.copyWith(
        status: deduped.isEmpty
            ? LeadsListStatus.empty
            : LeadsListStatus.loaded,
        leads: deduped,
        pagination: result.pagination,
        isRefreshing: false,
        isUpdatingResults: false,
        isLoadingMore: false,
        clearError: true,
        clearLoadMoreError: true,
        clearRefreshError: true,
      );
    } on RequestCancelledException {
      return;
    } on AppException catch (e) {
      if (!ref.mounted || generation != _requestGeneration) {
        return;
      }
      _applyFirstPageError(e.message, isRefresh: isRefresh);
    } catch (_) {
      if (!ref.mounted || generation != _requestGeneration) {
        return;
      }
      _applyFirstPageError(
        'Unable to load leads. Please try again.',
        isRefresh: isRefresh,
      );
    } finally {
      if (generation == _requestGeneration &&
          _inFlightFirstPageKey == queryKey) {
        _inFlightFirstPageKey = null;
      }
    }
  }

  void _applyFirstPageError(String message, {required bool isRefresh}) {
    if (isRefresh && state.leads.isNotEmpty) {
      state = state.copyWith(
        status: LeadsListStatus.loaded,
        isRefreshing: false,
        isUpdatingResults: false,
        refreshErrorMessage: message,
      );
      return;
    }

    state = state.copyWith(
      status: LeadsListStatus.error,
      leads: const [],
      clearPagination: true,
      isRefreshing: false,
      isUpdatingResults: false,
      isLoadingMore: false,
      errorMessage: message,
    );
  }

  List<LeadEntity> _deduplicateLeads(List<LeadEntity> items) {
    final seen = <String>{};
    final result = <LeadEntity>[];
    for (final lead in items) {
      if (seen.add(lead.id)) {
        result.add(lead);
      }
    }
    return result;
  }

  /// Synchronizes an updated lead from the detail screen back into the list
  /// without resetting scroll position or forcing an extra network fetch.
  void upsertUpdatedLead(LeadEntity updatedLead) {
    if (state.status != LeadsListStatus.loaded &&
        state.status != LeadsListStatus.empty) {
      return;
    }

    final index = state.leads.indexWhere((item) => item.id == updatedLead.id);
    if (index == -1) {
      return;
    }

    final matchesStatus =
        state.selectedStatus == null ||
        updatedLead.status == state.selectedStatus;
    final matchesPriority =
        state.selectedPriority == null ||
        updatedLead.priority == state.selectedPriority;

    final updatedList = [...state.leads];
    var nextPagination = state.pagination;

    if (matchesStatus && matchesPriority) {
      updatedList[index] = updatedLead;
    } else {
      updatedList.removeAt(index);
      if (nextPagination != null) {
        final nextTotal = nextPagination.total > 0
            ? nextPagination.total - 1
            : 0;
        nextPagination = PaginationMeta(
          page: nextPagination.page,
          limit: nextPagination.limit,
          total: nextTotal,
          totalPages: nextPagination.totalPages,
          hasNextPage: nextPagination.hasNextPage,
          hasPreviousPage: nextPagination.hasPreviousPage,
        );
      }
    }

    state = state.copyWith(
      status: updatedList.isEmpty
          ? LeadsListStatus.empty
          : LeadsListStatus.loaded,
      leads: updatedList,
      pagination: nextPagination,
    );
  }

  void _handleRealtimeSignal(LeadsRealtimeSignal signal) {
    if (!ref.mounted) return;

    switch (signal) {
      case LeadsAssignedSignal(:final leads, :final requiresListRefresh):
        if (leads.isNotEmpty) {
          applyRealtimeLeads(leads);
        }
        if (requiresListRefresh &&
            (state.status == LeadsListStatus.loaded ||
                state.status == LeadsListStatus.empty)) {
          unawaited(refreshFromRealtime());
        }
      case FollowUpUpdatedSignal(
        :final followUp,
        :final leadId,
        :final requiresRefresh,
      ):
        if (followUp != null) {
          _syncLeadSummaryFromFollowUp(followUp);
        } else if (requiresRefresh &&
            leadId != null &&
            state.leads.any((item) => item.id == leadId)) {
          unawaited(refreshFromRealtime());
        }
      case SocketReconnectedSignal():
        if (state.status == LeadsListStatus.loaded ||
            state.status == LeadsListStatus.empty) {
          unawaited(refreshFromRealtime());
        }
    }
  }

  /// Applies incoming Socket.IO lead payloads directly into the loaded/empty list
  /// while preserving active search, filters, sorting, and staleness guards.
  void applyRealtimeLeads(List<LeadEntity> incomingLeads) {
    if (incomingLeads.isEmpty) {
      return;
    }
    if (state.status != LeadsListStatus.loaded &&
        state.status != LeadsListStatus.empty) {
      return;
    }

    final updatedList = [...state.leads];
    var totalDelta = 0;

    for (final incoming in incomingLeads) {
      final existingIndex = updatedList.indexWhere(
        (item) => item.id == incoming.id,
      );
      final matchesFilters = _matchesCurrentFilters(incoming);

      if (existingIndex != -1) {
        final existing = updatedList[existingIndex];
        // Ignore older payloads that arrive out of order.
        if (incoming.updatedAt.isBefore(existing.updatedAt)) {
          continue;
        }
        if (matchesFilters) {
          updatedList[existingIndex] = incoming;
        } else {
          updatedList.removeAt(existingIndex);
          totalDelta--;
        }
      } else if (matchesFilters) {
        // Backend orders leads by createdAt DESC (newestFirst).
        updatedList.insert(0, incoming);
        totalDelta++;
      }
    }

    final deduped = _deduplicateLeads(updatedList);
    var nextPagination = state.pagination;
    if (totalDelta != 0) {
      if (nextPagination != null) {
        final nextTotal = (nextPagination.total + totalDelta).clamp(0, 1 << 30);
        nextPagination = PaginationMeta(
          page: nextPagination.page,
          limit: nextPagination.limit,
          total: nextTotal,
          totalPages: nextPagination.totalPages,
          hasNextPage: nextPagination.hasNextPage,
          hasPreviousPage: nextPagination.hasPreviousPage,
        );
      } else if (deduped.isNotEmpty) {
        nextPagination = PaginationMeta(
          page: 1,
          limit: pageSize,
          total: deduped.length,
          totalPages: 1,
          hasNextPage: false,
          hasPreviousPage: false,
        );
      }
    }

    state = state.copyWith(
      status: deduped.isEmpty ? LeadsListStatus.empty : LeadsListStatus.loaded,
      leads: deduped,
      pagination: nextPagination,
    );
  }

  void _syncLeadSummaryFromFollowUp(FollowUpEntity followUp) {
    if (state.status != LeadsListStatus.loaded) {
      return;
    }
    final index = state.leads.indexWhere((item) => item.id == followUp.leadId);
    if (index == -1) {
      return;
    }

    final existing = state.leads[index];
    if (followUp.updatedAt.isBefore(existing.updatedAt)) {
      return;
    }

    final patchedLead = LeadEntity(
      id: existing.id,
      customerId: existing.customerId,
      fullName: followUp.lead.fullName,
      companyName: existing.companyName,
      email: existing.email,
      phone: followUp.lead.phone,
      source: existing.source,
      notes: existing.notes,
      status: followUp.lead.status,
      priority: followUp.lead.priority,
      assignedToId: followUp.lead.assignedToId,
      assignedById: existing.assignedById,
      createdById: existing.createdById,
      assignedAt: existing.assignedAt,
      lastContactedAt: existing.lastContactedAt,
      createdAt: existing.createdAt,
      updatedAt: followUp.updatedAt,
      customer: existing.customer,
      assignedTo: existing.assignedTo,
      assignedBy: existing.assignedBy,
      createdBy: existing.createdBy,
      summary: existing.summary,
    );

    upsertUpdatedLead(patchedLead);
  }

  Future<void> refreshFromRealtime() async {
    if (state.isRefreshing ||
        state.isUpdatingResults ||
        state.status == LeadsListStatus.loading) {
      return;
    }
    _searchDebounce?.cancel();
    await _fetchFirstPage(isRefresh: true, force: true);
  }

  bool _matchesCurrentFilters(LeadEntity lead) {
    if (state.selectedStatus != null && lead.status != state.selectedStatus) {
      return false;
    }
    if (state.selectedPriority != null &&
        lead.priority != state.selectedPriority) {
      return false;
    }
    final query = state.searchQuery.trim().toLowerCase();
    if (query.isNotEmpty) {
      final matchesName = lead.fullName.toLowerCase().contains(query);
      final matchesCompany =
          lead.companyName?.toLowerCase().contains(query) ?? false;
      final matchesEmail = lead.email?.toLowerCase().contains(query) ?? false;
      final matchesPhone = lead.phone.toLowerCase().contains(query);
      final matchesSource = lead.source?.toLowerCase().contains(query) ?? false;
      if (!matchesName &&
          !matchesCompany &&
          !matchesEmail &&
          !matchesPhone &&
          !matchesSource) {
        return false;
      }
    }
    return true;
  }
}
