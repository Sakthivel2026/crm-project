import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/error/app_exception.dart';
import '../../../../../core/services/phone_dialer_service.dart';
import '../../../calls/domain/entities/call_log_entity.dart';
import '../../../calls/domain/entities/call_outcome.dart';
import '../../../calls/domain/repositories/calls_repository.dart';
import '../../../calls/domain/usecases/create_call_usecase.dart';
import '../../../calls/domain/usecases/get_calls_usecase.dart';
import '../../../calls/presentation/providers/calls_providers.dart';
import '../../../follow_ups/domain/entities/follow_up_entity.dart';
import '../../../follow_ups/domain/entities/follow_up_status.dart';
import '../../../follow_ups/domain/repositories/follow_ups_repository.dart';
import '../../../follow_ups/domain/usecases/create_follow_up_usecase.dart';
import '../../../follow_ups/domain/usecases/get_follow_ups_usecase.dart';
import '../../../follow_ups/domain/usecases/update_follow_up_status_usecase.dart';
import '../../../follow_ups/domain/usecases/update_follow_up_usecase.dart';
import '../../../follow_ups/presentation/providers/follow_ups_providers.dart';
import '../../data/models/lead_socket_event.dart';
import '../../domain/entities/lead_entity.dart';
import '../../domain/entities/lead_enums.dart';
import '../../domain/entities/lead_history_entry.dart';
import '../../domain/entities/paginated_leads_result.dart';
import '../../domain/repositories/leads_repository.dart';
import '../../domain/usecases/get_lead_detail_usecase.dart';
import '../../domain/usecases/get_lead_history_usecase.dart';
import '../../domain/usecases/update_lead_usecase.dart';
import 'leads_list_provider.dart';
import 'leads_providers.dart';
import 'leads_realtime_sync_provider.dart';

enum LeadDetailStatus { initial, loading, loaded, error }

enum LeadHistoryStatus { initial, loading, loaded, empty, error }

enum LeadLatestCallStatus { initial, loading, loaded, empty, error }

enum LeadFollowUpsStatus { initial, loading, loaded, empty, error }

class LeadDetailState {
  const LeadDetailState({
    this.detailStatus = LeadDetailStatus.initial,
    this.lead,
    this.detailErrorMessage,
    this.historyStatus = LeadHistoryStatus.initial,
    this.history = const [],
    this.historyPagination,
    this.isLoadingMoreHistory = false,
    this.historyErrorMessage,
    this.loadMoreHistoryErrorMessage,
    this.isUpdating = false,
    this.updateErrorMessage,
    this.updateFieldErrors = const {},
    this.latestCallStatus = LeadLatestCallStatus.initial,
    this.latestCall,
    this.latestCallErrorMessage,
    this.hasDialedRecently = false,
    this.dialerErrorMessage,
    this.isRecordingCall = false,
    this.recordCallErrorMessage,
    this.followUpsStatus = LeadFollowUpsStatus.initial,
    this.followUps = const [],
    this.followUpsErrorMessage,
    this.isSchedulingFollowUp = false,
    this.followUpMutationErrorMessage,
    this.mutatingFollowUpId,
  });

  final LeadDetailStatus detailStatus;
  final LeadEntity? lead;
  final String? detailErrorMessage;

  final LeadHistoryStatus historyStatus;
  final List<LeadHistoryEntry> history;
  final PaginationMeta? historyPagination;
  final bool isLoadingMoreHistory;
  final String? historyErrorMessage;
  final String? loadMoreHistoryErrorMessage;

  final bool isUpdating;
  final String? updateErrorMessage;
  final Map<String, String> updateFieldErrors;

  final LeadLatestCallStatus latestCallStatus;
  final CallLogEntity? latestCall;
  final String? latestCallErrorMessage;

  final bool hasDialedRecently;
  final String? dialerErrorMessage;

  final bool isRecordingCall;
  final String? recordCallErrorMessage;

  final LeadFollowUpsStatus followUpsStatus;
  final List<FollowUpEntity> followUps;
  final String? followUpsErrorMessage;
  final bool isSchedulingFollowUp;
  final String? followUpMutationErrorMessage;
  final String? mutatingFollowUpId;

  bool get hasMoreHistory => historyPagination?.hasNextPage ?? false;
  int get currentHistoryPage => historyPagination?.page ?? 0;

  List<FollowUpEntity> upcomingFollowUpsAt(DateTime now) =>
      followUps.where((item) => item.isUpcomingAt(now)).toList(growable: false);

  List<FollowUpEntity> overdueFollowUpsAt(DateTime now) => followUps
      .where(
        (item) => item.isOverdueAt(now) || item.status == FollowUpStatus.missed,
      )
      .toList(growable: false);

  List<FollowUpEntity> get completedFollowUps => followUps
      .where((item) => item.status == FollowUpStatus.completed)
      .toList(growable: false);

  List<FollowUpEntity> get cancelledFollowUps => followUps
      .where((item) => item.status == FollowUpStatus.cancelled)
      .toList(growable: false);

  FollowUpEntity? currentScheduledFollowUpAt(DateTime now) {
    final upcoming = upcomingFollowUpsAt(now);
    if (upcoming.isNotEmpty) {
      return upcoming.first;
    }
    final overdue = overdueFollowUpsAt(now);
    if (overdue.isNotEmpty) {
      return overdue.first;
    }
    return null;
  }

  LeadDetailState copyWith({
    LeadDetailStatus? detailStatus,
    LeadEntity? lead,
    bool clearLead = false,
    String? detailErrorMessage,
    bool clearDetailError = false,
    LeadHistoryStatus? historyStatus,
    List<LeadHistoryEntry>? history,
    PaginationMeta? historyPagination,
    bool clearHistoryPagination = false,
    bool? isLoadingMoreHistory,
    String? historyErrorMessage,
    bool clearHistoryError = false,
    String? loadMoreHistoryErrorMessage,
    bool clearLoadMoreHistoryError = false,
    bool? isUpdating,
    String? updateErrorMessage,
    bool clearUpdateError = false,
    Map<String, String>? updateFieldErrors,
    LeadLatestCallStatus? latestCallStatus,
    CallLogEntity? latestCall,
    bool clearLatestCall = false,
    String? latestCallErrorMessage,
    bool clearLatestCallError = false,
    bool? hasDialedRecently,
    String? dialerErrorMessage,
    bool clearDialerError = false,
    bool? isRecordingCall,
    String? recordCallErrorMessage,
    bool clearRecordCallError = false,
    LeadFollowUpsStatus? followUpsStatus,
    List<FollowUpEntity>? followUps,
    String? followUpsErrorMessage,
    bool clearFollowUpsError = false,
    bool? isSchedulingFollowUp,
    String? followUpMutationErrorMessage,
    bool clearFollowUpMutationError = false,
    String? mutatingFollowUpId,
    bool clearMutatingFollowUpId = false,
  }) {
    return LeadDetailState(
      detailStatus: detailStatus ?? this.detailStatus,
      lead: clearLead ? null : (lead ?? this.lead),
      detailErrorMessage: clearDetailError
          ? null
          : (detailErrorMessage ?? this.detailErrorMessage),
      historyStatus: historyStatus ?? this.historyStatus,
      history: history ?? this.history,
      historyPagination: clearHistoryPagination
          ? null
          : (historyPagination ?? this.historyPagination),
      isLoadingMoreHistory: isLoadingMoreHistory ?? this.isLoadingMoreHistory,
      historyErrorMessage: clearHistoryError
          ? null
          : (historyErrorMessage ?? this.historyErrorMessage),
      loadMoreHistoryErrorMessage: clearLoadMoreHistoryError
          ? null
          : (loadMoreHistoryErrorMessage ?? this.loadMoreHistoryErrorMessage),
      isUpdating: isUpdating ?? this.isUpdating,
      updateErrorMessage: clearUpdateError
          ? null
          : (updateErrorMessage ?? this.updateErrorMessage),
      updateFieldErrors: updateFieldErrors ?? this.updateFieldErrors,
      latestCallStatus: latestCallStatus ?? this.latestCallStatus,
      latestCall: clearLatestCall ? null : (latestCall ?? this.latestCall),
      latestCallErrorMessage: clearLatestCallError
          ? null
          : (latestCallErrorMessage ?? this.latestCallErrorMessage),
      hasDialedRecently: hasDialedRecently ?? this.hasDialedRecently,
      dialerErrorMessage: clearDialerError
          ? null
          : (dialerErrorMessage ?? this.dialerErrorMessage),
      isRecordingCall: isRecordingCall ?? this.isRecordingCall,
      recordCallErrorMessage: clearRecordCallError
          ? null
          : (recordCallErrorMessage ?? this.recordCallErrorMessage),
      followUpsStatus: followUpsStatus ?? this.followUpsStatus,
      followUps: followUps ?? this.followUps,
      followUpsErrorMessage: clearFollowUpsError
          ? null
          : (followUpsErrorMessage ?? this.followUpsErrorMessage),
      isSchedulingFollowUp: isSchedulingFollowUp ?? this.isSchedulingFollowUp,
      followUpMutationErrorMessage: clearFollowUpMutationError
          ? null
          : (followUpMutationErrorMessage ?? this.followUpMutationErrorMessage),
      mutatingFollowUpId: clearMutatingFollowUpId
          ? null
          : (mutatingFollowUpId ?? this.mutatingFollowUpId),
    );
  }
}

final leadDetailProvider = NotifierProvider.autoDispose
    .family<LeadDetailNotifier, LeadDetailState, String>(
      LeadDetailNotifier.new,
    );

class LeadDetailNotifier extends Notifier<LeadDetailState> {
  LeadDetailNotifier(this.leadId);

  static const int historyPageSize = 15;

  final String leadId;

  GetLeadDetailUseCase get _getLeadDetail =>
      ref.read(getLeadDetailUseCaseProvider);
  GetLeadHistoryUseCase get _getLeadHistory =>
      ref.read(getLeadHistoryUseCaseProvider);
  UpdateLeadUseCase get _updateLead => ref.read(updateLeadUseCaseProvider);
  PhoneDialerService get _phoneDialer => ref.read(phoneDialerServiceProvider);
  GetCallsUseCase get _getCalls => ref.read(getCallsUseCaseProvider);
  CreateCallUseCase get _createCall => ref.read(createCallUseCaseProvider);
  GetFollowUpsUseCase get _getFollowUps =>
      ref.read(getFollowUpsUseCaseProvider);
  CreateFollowUpUseCase get _createFollowUp =>
      ref.read(createFollowUpUseCaseProvider);
  UpdateFollowUpUseCase get _updateFollowUp =>
      ref.read(updateFollowUpUseCaseProvider);
  UpdateFollowUpStatusUseCase get _updateFollowUpStatus =>
      ref.read(updateFollowUpStatusUseCaseProvider);

  int _detailGeneration = 0;
  int _historyGeneration = 0;
  int _latestCallGeneration = 0;
  int _followUpsGeneration = 0;
  bool _isDetailInFlight = false;
  bool _isHistoryFirstPageInFlight = false;
  bool _isLatestCallInFlight = false;
  bool _isFollowUpsInFlight = false;
  StreamSubscription<LeadsRealtimeSignal>? _realtimeSubscription;

  @override
  LeadDetailState build() {
    final realtimeService = ref.read(leadsRealtimeSyncProvider);
    _realtimeSubscription?.cancel();
    _realtimeSubscription = realtimeService.signals.listen(
      _handleRealtimeSignal,
    );

    ref.onDispose(() {
      unawaited(_realtimeSubscription?.cancel());
      _realtimeSubscription = null;
    });
    return const LeadDetailState();
  }

  Future<void> loadInitial() async {
    await Future.wait([
      if (state.detailStatus == LeadDetailStatus.initial) loadDetail(),
      if (state.historyStatus == LeadHistoryStatus.initial) loadHistory(),
      if (state.latestCallStatus == LeadLatestCallStatus.initial)
        loadLatestCall(),
      if (state.followUpsStatus == LeadFollowUpsStatus.initial) loadFollowUps(),
    ]);
  }

  Future<void> refreshAll() async {
    await Future.wait([
      loadDetail(force: true),
      loadHistory(force: true),
      loadLatestCall(force: true),
      loadFollowUps(force: true),
    ]);
  }

  Future<void> loadDetail({bool force = false}) async {
    if (!force && _isDetailInFlight) {
      return;
    }

    final generation = ++_detailGeneration;
    _isDetailInFlight = true;

    state = state.copyWith(
      detailStatus: state.lead == null
          ? LeadDetailStatus.loading
          : state.detailStatus,
      clearDetailError: true,
    );

    try {
      final fetched = await _getLeadDetail(leadId);
      if (!ref.mounted ||
          generation != _detailGeneration ||
          fetched.id != leadId) {
        return;
      }

      state = state.copyWith(
        detailStatus: LeadDetailStatus.loaded,
        lead: fetched,
        clearDetailError: true,
      );
    } on AppException catch (e) {
      if (!ref.mounted || generation != _detailGeneration) {
        return;
      }
      state = state.copyWith(
        detailStatus: LeadDetailStatus.error,
        detailErrorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted || generation != _detailGeneration) {
        return;
      }
      state = state.copyWith(
        detailStatus: LeadDetailStatus.error,
        detailErrorMessage: 'Unable to load lead details. Please try again.',
      );
    } finally {
      if (generation == _detailGeneration) {
        _isDetailInFlight = false;
      }
    }
  }

  Future<void> loadHistory({bool force = false}) async {
    if (!force && _isHistoryFirstPageInFlight) {
      return;
    }

    final generation = ++_historyGeneration;
    _isHistoryFirstPageInFlight = true;

    state = state.copyWith(
      historyStatus: LeadHistoryStatus.loading,
      isLoadingMoreHistory: false,
      clearHistoryError: true,
      clearLoadMoreHistoryError: true,
    );

    try {
      final result = await _getLeadHistory(
        GetLeadHistoryParams(leadId: leadId, page: 1, limit: historyPageSize),
      );
      if (!ref.mounted ||
          generation != _historyGeneration ||
          result.lead.id != leadId) {
        return;
      }

      state = state.copyWith(
        historyStatus: result.history.isEmpty
            ? LeadHistoryStatus.empty
            : LeadHistoryStatus.loaded,
        history: _deduplicateHistory(result.history),
        historyPagination: result.pagination,
        isLoadingMoreHistory: false,
        clearHistoryError: true,
        clearLoadMoreHistoryError: true,
      );
    } on AppException catch (e) {
      if (!ref.mounted || generation != _historyGeneration) {
        return;
      }
      state = state.copyWith(
        historyStatus: LeadHistoryStatus.error,
        isLoadingMoreHistory: false,
        historyErrorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted || generation != _historyGeneration) {
        return;
      }
      state = state.copyWith(
        historyStatus: LeadHistoryStatus.error,
        isLoadingMoreHistory: false,
        historyErrorMessage: 'Unable to load lead history. Please try again.',
      );
    } finally {
      if (generation == _historyGeneration) {
        _isHistoryFirstPageInFlight = false;
      }
    }
  }

  Future<void> loadMoreHistory() async {
    if (state.historyStatus != LeadHistoryStatus.loaded ||
        state.isLoadingMoreHistory ||
        !state.hasMoreHistory) {
      return;
    }

    final generation = _historyGeneration;
    final nextPage = state.currentHistoryPage + 1;

    state = state.copyWith(
      isLoadingMoreHistory: true,
      clearLoadMoreHistoryError: true,
    );

    try {
      final result = await _getLeadHistory(
        GetLeadHistoryParams(
          leadId: leadId,
          page: nextPage,
          limit: historyPageSize,
        ),
      );
      if (!ref.mounted ||
          generation != _historyGeneration ||
          result.lead.id != leadId) {
        return;
      }

      final existingIds = state.history.map((e) => e.id).toSet();
      final appended = result.history
          .where((e) => !existingIds.contains(e.id))
          .toList();

      state = state.copyWith(
        historyStatus: LeadHistoryStatus.loaded,
        history: [...state.history, ...appended],
        historyPagination: result.pagination,
        isLoadingMoreHistory: false,
        clearLoadMoreHistoryError: true,
      );
    } on AppException catch (e) {
      if (!ref.mounted || generation != _historyGeneration) {
        return;
      }
      state = state.copyWith(
        isLoadingMoreHistory: false,
        loadMoreHistoryErrorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted || generation != _historyGeneration) {
        return;
      }
      state = state.copyWith(
        isLoadingMoreHistory: false,
        loadMoreHistoryErrorMessage: 'Unable to load more history.',
      );
    }
  }

  Future<bool> updateLead({
    LeadStatus? status,
    LeadPriority? priority,
    String? notesInput,
    bool? notesChangedOverride,
  }) async {
    if (state.isUpdating) {
      return false;
    }

    final current = state.lead;
    if (current == null) {
      return false;
    }

    final nextStatus = (status != null && status != current.status)
        ? status
        : null;
    final nextPriority = (priority != null && priority != current.priority)
        ? priority
        : null;

    final currentNotesNormalized = current.notes?.trim() ?? '';
    final incomingNotesNormalized = notesInput?.trim() ?? '';
    final notesDidChange =
        notesChangedOverride ??
        (notesInput != null &&
            incomingNotesNormalized != currentNotesNormalized);

    String? notesToSend;
    var clearNotes = false;

    if (notesDidChange) {
      if (incomingNotesNormalized.isEmpty) {
        if (currentNotesNormalized.isNotEmpty) {
          clearNotes = true;
        }
      } else {
        notesToSend = incomingNotesNormalized;
      }
    }

    if (nextStatus == null &&
        nextPriority == null &&
        notesToSend == null &&
        !clearNotes) {
      state = state.copyWith(
        updateErrorMessage:
            'Make a change to status, priority, or notes before saving.',
        updateFieldErrors: const {},
      );
      return false;
    }

    state = state.copyWith(
      isUpdating: true,
      clearUpdateError: true,
      updateFieldErrors: const {},
    );

    try {
      final updated = await _updateLead(
        UpdateLeadParams(
          leadId: leadId,
          status: nextStatus,
          priority: nextPriority,
          notes: notesToSend,
          clearNotes: clearNotes,
        ),
      );
      if (!ref.mounted || updated.id != leadId) {
        return false;
      }

      state = state.copyWith(
        detailStatus: LeadDetailStatus.loaded,
        lead: updated,
        isUpdating: false,
        clearUpdateError: true,
        updateFieldErrors: const {},
      );

      // Update the list card cleanly and refresh detail + history timeline.
      ref.read(leadsListProvider.notifier).upsertUpdatedLead(updated);
      unawaited(loadHistory(force: true));

      return true;
    } on ValidationException catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUpdating: false,
        updateErrorMessage: e.message,
        updateFieldErrors: e.fieldErrors,
      );
      return false;
    } on AppException catch (e) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUpdating: false,
        updateErrorMessage: e.message,
        updateFieldErrors: const {},
      );
      return false;
    } catch (_) {
      if (!ref.mounted) return false;
      state = state.copyWith(
        isUpdating: false,
        updateErrorMessage: 'Unable to update lead. Please try again.',
        updateFieldErrors: const {},
      );
      return false;
    }
  }

  void clearUpdateError() {
    if (state.updateErrorMessage != null ||
        state.updateFieldErrors.isNotEmpty) {
      state = state.copyWith(
        clearUpdateError: true,
        updateFieldErrors: const {},
      );
    }
  }

  Future<void> loadLatestCall({bool force = false}) async {
    if (_isLatestCallInFlight && !force) {
      return;
    }

    final generation = ++_latestCallGeneration;
    _isLatestCallInFlight = true;

    state = state.copyWith(
      latestCallStatus: state.latestCall == null
          ? LeadLatestCallStatus.loading
          : state.latestCallStatus,
      clearLatestCallError: true,
    );

    try {
      final result = await _getCalls(
        GetCallsParams(page: 1, limit: 1, leadId: leadId),
      );
      if (!ref.mounted || generation != _latestCallGeneration) {
        return;
      }

      if (result.calls.isEmpty) {
        state = state.copyWith(
          latestCallStatus: LeadLatestCallStatus.empty,
          clearLatestCall: true,
          clearLatestCallError: true,
        );
        return;
      }

      state = state.copyWith(
        latestCallStatus: LeadLatestCallStatus.loaded,
        latestCall: result.calls.first,
        clearLatestCallError: true,
      );
    } on AppException catch (e) {
      if (!ref.mounted || generation != _latestCallGeneration) {
        return;
      }
      state = state.copyWith(
        latestCallStatus: state.latestCall != null
            ? LeadLatestCallStatus.loaded
            : LeadLatestCallStatus.error,
        latestCallErrorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted || generation != _latestCallGeneration) {
        return;
      }
      state = state.copyWith(
        latestCallStatus: state.latestCall != null
            ? LeadLatestCallStatus.loaded
            : LeadLatestCallStatus.error,
        latestCallErrorMessage: 'Unable to load latest call interaction.',
      );
    } finally {
      _isLatestCallInFlight = false;
    }
  }

  Future<PhoneDialResult> launchDialer() async {
    if (state.dialerErrorMessage != null) {
      state = state.copyWith(clearDialerError: true);
    }

    final result = await _phoneDialer.launchDialer(state.lead?.phone);
    if (!ref.mounted) {
      return result;
    }

    if (result.isSuccess) {
      state = state.copyWith(hasDialedRecently: true, clearDialerError: true);
    } else {
      state = state.copyWith(dialerErrorMessage: result.message);
    }

    return result;
  }

  Future<CallLogEntity?> recordCall({
    required CallOutcome outcome,
    int durationSeconds = 0,
    String? notesInput,
  }) async {
    if (state.isRecordingCall) {
      return null;
    }

    final current = state.lead;
    if (current == null) {
      return null;
    }

    state = state.copyWith(isRecordingCall: true, clearRecordCallError: true);

    final trimmedNotes = notesInput?.trim();
    final trimmedPhone = current.phone.trim();

    try {
      final created = await _createCall(
        CreateCallParams(
          leadId: leadId,
          customerId: current.customerId,
          phoneNumber: trimmedPhone.isEmpty ? null : trimmedPhone,
          outcome: outcome,
          durationSeconds: durationSeconds,
          notes: (trimmedNotes == null || trimmedNotes.isEmpty)
              ? null
              : trimmedNotes,
          calledAt: DateTime.now().toUtc(),
        ),
      );

      if (!ref.mounted) {
        return null;
      }

      state = state.copyWith(
        latestCallStatus: LeadLatestCallStatus.loaded,
        latestCall: created,
        isRecordingCall: false,
        clearRecordCallError: true,
        hasDialedRecently: false,
        clearDialerError: true,
      );

      await Future.wait([loadDetail(force: true), loadHistory(force: true)]);

      if (ref.mounted && state.lead != null) {
        ref.read(leadsListProvider.notifier).upsertUpdatedLead(state.lead!);
      }

      return created;
    } on ValidationException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isRecordingCall: false,
        recordCallErrorMessage: e.message,
      );
      return null;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isRecordingCall: false,
        recordCallErrorMessage: e.message,
      );
      return null;
    } on ArgumentError catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isRecordingCall: false,
        recordCallErrorMessage: e.message.toString(),
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isRecordingCall: false,
        recordCallErrorMessage: 'Unable to record call. Please try again.',
      );
      return null;
    }
  }

  void clearDialerError() {
    if (state.dialerErrorMessage != null) {
      state = state.copyWith(clearDialerError: true);
    }
  }

  void dismissPostDialPrompt() {
    if (state.hasDialedRecently) {
      state = state.copyWith(hasDialedRecently: false);
    }
  }

  void clearRecordCallError() {
    if (state.recordCallErrorMessage != null) {
      state = state.copyWith(clearRecordCallError: true);
    }
  }

  Future<void> loadFollowUps({bool force = false}) async {
    if (_isFollowUpsInFlight && !force) {
      return;
    }

    final generation = ++_followUpsGeneration;
    _isFollowUpsInFlight = true;

    state = state.copyWith(
      followUpsStatus: state.followUps.isEmpty
          ? LeadFollowUpsStatus.loading
          : state.followUpsStatus,
      clearFollowUpsError: true,
    );

    try {
      final result = await _getFollowUps(
        GetFollowUpsParams(page: 1, limit: 25, leadId: leadId),
      );
      if (!ref.mounted || generation != _followUpsGeneration) {
        return;
      }

      final sorted = _sortFollowUps(result.followUps);
      state = state.copyWith(
        followUpsStatus: sorted.isEmpty
            ? LeadFollowUpsStatus.empty
            : LeadFollowUpsStatus.loaded,
        followUps: sorted,
        clearFollowUpsError: true,
      );
    } on AppException catch (e) {
      if (!ref.mounted || generation != _followUpsGeneration) {
        return;
      }
      state = state.copyWith(
        followUpsStatus: state.followUps.isNotEmpty
            ? LeadFollowUpsStatus.loaded
            : LeadFollowUpsStatus.error,
        followUpsErrorMessage: e.message,
      );
    } catch (_) {
      if (!ref.mounted || generation != _followUpsGeneration) {
        return;
      }
      state = state.copyWith(
        followUpsStatus: state.followUps.isNotEmpty
            ? LeadFollowUpsStatus.loaded
            : LeadFollowUpsStatus.error,
        followUpsErrorMessage: 'Unable to load follow-ups.',
      );
    } finally {
      _isFollowUpsInFlight = false;
    }
  }

  Future<FollowUpEntity?> scheduleFollowUp({
    required DateTime scheduledAt,
    String? notesInput,
    String? callLogId,
  }) async {
    if (state.isSchedulingFollowUp) {
      return null;
    }

    final current = state.lead;
    if (current == null) {
      return null;
    }

    state = state.copyWith(
      isSchedulingFollowUp: true,
      clearFollowUpMutationError: true,
    );

    final trimmedNotes = notesInput?.trim();
    try {
      final created = await _createFollowUp(
        CreateFollowUpParams(
          leadId: leadId,
          customerId: current.customerId,
          callLogId: callLogId,
          scheduledAt: scheduledAt.toUtc(),
          notes: (trimmedNotes == null || trimmedNotes.isEmpty)
              ? null
              : trimmedNotes,
        ),
      );
      if (!ref.mounted) {
        return null;
      }

      final merged = _sortFollowUps([
        created,
        ...state.followUps.where((item) => item.id != created.id),
      ]);

      state = state.copyWith(
        followUpsStatus: LeadFollowUpsStatus.loaded,
        followUps: merged,
        isSchedulingFollowUp: false,
        clearFollowUpMutationError: true,
      );

      await Future.wait([
        loadDetail(force: true),
        loadHistory(force: true),
        loadFollowUps(force: true),
      ]);

      if (ref.mounted && state.lead != null) {
        ref.read(leadsListProvider.notifier).upsertUpdatedLead(state.lead!);
      }

      return created;
    } on ValidationException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSchedulingFollowUp: false,
        followUpMutationErrorMessage: e.message,
      );
      return null;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSchedulingFollowUp: false,
        followUpMutationErrorMessage: e.message,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSchedulingFollowUp: false,
        followUpMutationErrorMessage:
            'Unable to schedule follow-up. Please try again.',
      );
      return null;
    }
  }

  Future<FollowUpEntity?> rescheduleFollowUp({
    required FollowUpEntity existing,
    required DateTime scheduledAt,
    String? notesInput,
    bool clearNotes = false,
  }) async {
    if (state.isSchedulingFollowUp) {
      return null;
    }

    state = state.copyWith(
      isSchedulingFollowUp: true,
      clearFollowUpMutationError: true,
    );

    final trimmedNotes = notesInput?.trim();
    final nextNotes = (trimmedNotes == null || trimmedNotes.isEmpty)
        ? null
        : trimmedNotes;
    final shouldClearNotes =
        clearNotes ||
        (notesInput != null && nextNotes == null && existing.notes != null);

    try {
      final updated = await _updateFollowUp(
        UpdateFollowUpParams(
          followUpId: existing.id,
          scheduledAt: scheduledAt.toUtc(),
          status: existing.status == FollowUpStatus.missed
              ? FollowUpStatus.pending
              : null,
          notes: shouldClearNotes ? null : nextNotes,
          clearNotes: shouldClearNotes,
        ),
      );
      if (!ref.mounted) {
        return null;
      }

      final merged = _sortFollowUps([
        updated,
        ...state.followUps.where((item) => item.id != updated.id),
      ]);

      state = state.copyWith(
        followUpsStatus: LeadFollowUpsStatus.loaded,
        followUps: merged,
        isSchedulingFollowUp: false,
        clearFollowUpMutationError: true,
      );

      await Future.wait([
        loadDetail(force: true),
        loadHistory(force: true),
        loadFollowUps(force: true),
      ]);

      if (ref.mounted && state.lead != null) {
        ref.read(leadsListProvider.notifier).upsertUpdatedLead(state.lead!);
      }

      return updated;
    } on ValidationException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSchedulingFollowUp: false,
        followUpMutationErrorMessage: e.message,
      );
      return null;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSchedulingFollowUp: false,
        followUpMutationErrorMessage: e.message,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        isSchedulingFollowUp: false,
        followUpMutationErrorMessage:
            'Unable to reschedule follow-up. Please try again.',
      );
      return null;
    }
  }

  Future<FollowUpEntity?> updateFollowUpStatus({
    required String followUpId,
    required FollowUpStatus status,
    String? notesInput,
  }) async {
    if (state.mutatingFollowUpId != null) {
      return null;
    }

    state = state.copyWith(
      mutatingFollowUpId: followUpId,
      clearFollowUpMutationError: true,
    );

    final trimmedNotes = notesInput?.trim();
    try {
      final updated = await _updateFollowUpStatus(
        UpdateFollowUpStatusParams(
          followUpId: followUpId,
          status: status,
          notes: (trimmedNotes == null || trimmedNotes.isEmpty)
              ? null
              : trimmedNotes,
        ),
      );
      if (!ref.mounted) {
        return null;
      }

      final merged = _sortFollowUps([
        updated,
        ...state.followUps.where((item) => item.id != updated.id),
      ]);

      state = state.copyWith(
        followUpsStatus: LeadFollowUpsStatus.loaded,
        followUps: merged,
        clearMutatingFollowUpId: true,
        clearFollowUpMutationError: true,
      );

      await Future.wait([
        loadDetail(force: true),
        loadHistory(force: true),
        loadFollowUps(force: true),
      ]);

      if (ref.mounted && state.lead != null) {
        ref.read(leadsListProvider.notifier).upsertUpdatedLead(state.lead!);
      }

      return updated;
    } on ValidationException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        clearMutatingFollowUpId: true,
        followUpMutationErrorMessage: e.message,
      );
      return null;
    } on AppException catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        clearMutatingFollowUpId: true,
        followUpMutationErrorMessage: e.message,
      );
      return null;
    } catch (_) {
      if (!ref.mounted) return null;
      state = state.copyWith(
        clearMutatingFollowUpId: true,
        followUpMutationErrorMessage:
            'Unable to update follow-up status. Please try again.',
      );
      return null;
    }
  }

  void clearFollowUpMutationError() {
    if (state.followUpMutationErrorMessage != null) {
      state = state.copyWith(clearFollowUpMutationError: true);
    }
  }

  void _handleRealtimeSignal(LeadsRealtimeSignal signal) {
    if (!ref.mounted) return;

    switch (signal) {
      case LeadsAssignedSignal(
        :final leads,
        :final requiresListRefresh,
        :final incompleteLeadIds,
      ):
        LeadEntity? matchedLead;
        for (final candidate in leads) {
          if (candidate.id == leadId) {
            matchedLead = candidate;
            break;
          }
        }
        if (matchedLead != null) {
          _applyRealtimeLead(matchedLead);
        } else if (requiresListRefresh &&
            (incompleteLeadIds.contains(leadId) || incompleteLeadIds.isEmpty) &&
            (state.detailStatus == LeadDetailStatus.loaded ||
                state.detailStatus == LeadDetailStatus.error)) {
          unawaited(loadDetail(force: true));
          unawaited(loadHistory(force: true));
        }
      case FollowUpUpdatedSignal(
        :final action,
        :final followUp,
        :final followUpId,
        leadId: final eventLeadId,
        :final requiresRefresh,
      ):
        final targetLeadId = followUp?.leadId ?? eventLeadId;
        if (targetLeadId != leadId) {
          return;
        }
        _applyRealtimeFollowUpSignal(
          action: action,
          followUp: followUp,
          followUpId: followUpId,
          requiresRefresh: requiresRefresh,
        );
      case SocketReconnectedSignal():
        if (state.detailStatus == LeadDetailStatus.loaded ||
            state.detailStatus == LeadDetailStatus.error) {
          unawaited(refreshAll());
        }
    }
  }

  void _applyRealtimeLead(LeadEntity incoming) {
    final current = state.lead;
    if (current != null && incoming.updatedAt.isBefore(current.updatedAt)) {
      return;
    }

    state = state.copyWith(
      detailStatus: LeadDetailStatus.loaded,
      lead: incoming,
      clearDetailError: true,
    );

    if (state.historyStatus != LeadHistoryStatus.initial) {
      unawaited(loadHistory(force: true));
    }
  }

  void _applyRealtimeFollowUpSignal({
    required FollowUpRealtimeAction action,
    required FollowUpEntity? followUp,
    required String? followUpId,
    required bool requiresRefresh,
  }) {
    if (action == FollowUpRealtimeAction.deleted && followUpId != null) {
      final remaining = state.followUps
          .where((item) => item.id != followUpId)
          .toList(growable: false);
      state = state.copyWith(
        followUpsStatus: remaining.isEmpty
            ? LeadFollowUpsStatus.empty
            : LeadFollowUpsStatus.loaded,
        followUps: remaining,
        clearFollowUpsError: true,
      );
      if (state.detailStatus == LeadDetailStatus.loaded) {
        unawaited(loadDetail(force: true));
        unawaited(loadHistory(force: true));
      }
      return;
    }

    if (followUp != null && !requiresRefresh) {
      FollowUpEntity? existing;
      for (final item in state.followUps) {
        if (item.id == followUp.id) {
          existing = item;
          break;
        }
      }
      if (existing != null && followUp.updatedAt.isBefore(existing.updatedAt)) {
        return;
      }

      final merged = _sortFollowUps([
        followUp,
        ...state.followUps.where((item) => item.id != followUp.id),
      ]);

      LeadEntity? nextLead = state.lead;
      if (nextLead != null &&
          !followUp.updatedAt.isBefore(nextLead.updatedAt)) {
        nextLead = LeadEntity(
          id: nextLead.id,
          customerId: nextLead.customerId,
          fullName: followUp.lead.fullName,
          companyName: nextLead.companyName,
          email: nextLead.email,
          phone: followUp.lead.phone,
          source: nextLead.source,
          notes: nextLead.notes,
          status: followUp.lead.status,
          priority: followUp.lead.priority,
          assignedToId: followUp.lead.assignedToId,
          assignedById: nextLead.assignedById,
          createdById: nextLead.createdById,
          assignedAt: nextLead.assignedAt,
          lastContactedAt: nextLead.lastContactedAt,
          createdAt: nextLead.createdAt,
          updatedAt: followUp.updatedAt,
          customer: nextLead.customer,
          assignedTo: nextLead.assignedTo,
          assignedBy: nextLead.assignedBy,
          createdBy: nextLead.createdBy,
          summary: nextLead.summary,
        );
      }

      state = state.copyWith(
        followUpsStatus: LeadFollowUpsStatus.loaded,
        followUps: merged,
        lead: nextLead,
        clearFollowUpsError: true,
      );

      if (state.historyStatus != LeadHistoryStatus.initial) {
        unawaited(loadHistory(force: true));
      }
      return;
    }

    if (state.detailStatus == LeadDetailStatus.loaded ||
        state.detailStatus == LeadDetailStatus.error) {
      unawaited(loadFollowUps(force: true));
      unawaited(loadDetail(force: true));
      unawaited(loadHistory(force: true));
    }
  }

  List<FollowUpEntity> _sortFollowUps(List<FollowUpEntity> items) {
    final copy = List<FollowUpEntity>.of(items);
    copy.sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
    return copy;
  }

  List<LeadHistoryEntry> _deduplicateHistory(List<LeadHistoryEntry> items) {
    final seen = <String>{};
    final result = <LeadHistoryEntry>[];
    for (final entry in items) {
      if (seen.add(entry.id)) {
        result.add(entry);
      }
    }
    return result;
  }
}
