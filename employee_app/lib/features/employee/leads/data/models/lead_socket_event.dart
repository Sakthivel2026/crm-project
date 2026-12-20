import '../../../follow_ups/data/models/follow_up_model.dart';
import '../../../follow_ups/domain/entities/follow_up_entity.dart';
import '../../domain/entities/lead_entity.dart';
import '../models/lead_model.dart';

sealed class LeadsRealtimeSignal {
  const LeadsRealtimeSignal();
}

class LeadsAssignedSignal extends LeadsRealtimeSignal {
  const LeadsAssignedSignal({
    required this.leads,
    this.requiresListRefresh = false,
    this.incompleteLeadIds = const {},
  });

  final List<LeadEntity> leads;
  final bool requiresListRefresh;
  final Set<String> incompleteLeadIds;
}

enum FollowUpRealtimeAction {
  created,
  updated,
  statusChanged,
  deleted,
  unknown;

  static FollowUpRealtimeAction fromRaw(String? raw) {
    switch (raw) {
      case 'CREATED':
        return FollowUpRealtimeAction.created;
      case 'UPDATED':
        return FollowUpRealtimeAction.updated;
      case 'STATUS_CHANGED':
        return FollowUpRealtimeAction.statusChanged;
      case 'DELETED':
        return FollowUpRealtimeAction.deleted;
      default:
        return FollowUpRealtimeAction.unknown;
    }
  }
}

class FollowUpUpdatedSignal extends LeadsRealtimeSignal {
  const FollowUpUpdatedSignal({
    required this.action,
    this.followUp,
    this.followUpId,
    this.leadId,
    this.requiresRefresh = false,
  });

  final FollowUpRealtimeAction action;
  final FollowUpEntity? followUp;
  final String? followUpId;
  final String? leadId;
  final bool requiresRefresh;
}

class SocketReconnectedSignal extends LeadsRealtimeSignal {
  const SocketReconnectedSignal();
}

abstract final class LeadSocketEventParser {
  static LeadsAssignedSignal? parseLeadAssigned(dynamic rawPayload) {
    final map = _asStringMap(rawPayload);
    if (map == null) {
      return null;
    }

    final leadMap = _asStringMap(map['lead']);
    if (leadMap != null) {
      try {
        final lead = LeadModel.fromJson(leadMap).toEntity();
        return LeadsAssignedSignal(leads: [lead]);
      } catch (_) {
        final fallbackId =
            _extractId(leadMap['id']) ?? _extractId(map['leadId']);
        return LeadsAssignedSignal(
          leads: const [],
          requiresListRefresh: true,
          incompleteLeadIds: fallbackId != null ? {fallbackId} : const {},
        );
      }
    }

    final fallbackId = _extractId(map['leadId']);
    if (fallbackId != null) {
      return LeadsAssignedSignal(
        leads: const [],
        requiresListRefresh: true,
        incompleteLeadIds: {fallbackId},
      );
    }

    return const LeadsAssignedSignal(leads: [], requiresListRefresh: true);
  }

  static LeadsAssignedSignal? parseBulkLeadsAssigned(dynamic rawPayload) {
    final map = _asStringMap(rawPayload);
    if (map == null) {
      return null;
    }

    final leadsRaw = map['leads'];
    if (leadsRaw is! List) {
      return const LeadsAssignedSignal(leads: [], requiresListRefresh: true);
    }

    final parsedLeads = <LeadEntity>[];
    final incompleteIds = <String>{};
    var hasIncomplete = false;

    for (final item in leadsRaw) {
      final itemMap = _asStringMap(item);
      if (itemMap == null) {
        hasIncomplete = true;
        continue;
      }
      try {
        parsedLeads.add(LeadModel.fromJson(itemMap).toEntity());
      } catch (_) {
        hasIncomplete = true;
        final id = _extractId(itemMap['id']);
        if (id != null) {
          incompleteIds.add(id);
        }
      }
    }

    return LeadsAssignedSignal(
      leads: parsedLeads,
      requiresListRefresh:
          hasIncomplete || (parsedLeads.isEmpty && leadsRaw.isNotEmpty),
      incompleteLeadIds: incompleteIds,
    );
  }

  static FollowUpUpdatedSignal? parseFollowUpUpdated(dynamic rawPayload) {
    final map = _asStringMap(rawPayload);
    if (map == null) {
      return null;
    }

    final action = FollowUpRealtimeAction.fromRaw(map['action']?.toString());
    if (action == FollowUpRealtimeAction.deleted) {
      final followUpId = _extractId(map['followUpId']);
      final leadId = _extractId(map['leadId']);
      return FollowUpUpdatedSignal(
        action: action,
        followUpId: followUpId,
        leadId: leadId,
        requiresRefresh: followUpId == null || leadId == null,
      );
    }

    final followUpMap = _asStringMap(map['followUp']);
    if (followUpMap != null) {
      try {
        final followUp = FollowUpModel.fromJson(followUpMap).toEntity();
        return FollowUpUpdatedSignal(
          action: action,
          followUp: followUp,
          followUpId: followUp.id,
          leadId: followUp.leadId,
        );
      } catch (_) {
        final leadId =
            _extractId(followUpMap['leadId']) ?? _extractId(map['leadId']);
        final followUpId =
            _extractId(followUpMap['id']) ?? _extractId(map['followUpId']);
        return FollowUpUpdatedSignal(
          action: action,
          followUpId: followUpId,
          leadId: leadId,
          requiresRefresh: true,
        );
      }
    }

    final leadId = _extractId(map['leadId']);
    final followUpId = _extractId(map['followUpId']);
    return FollowUpUpdatedSignal(
      action: action,
      followUpId: followUpId,
      leadId: leadId,
      requiresRefresh: true,
    );
  }

  static Map<String, dynamic>? _asStringMap(dynamic raw) {
    if (raw is Map<String, dynamic>) {
      return raw;
    }
    if (raw is Map) {
      return raw.map((key, value) => MapEntry(key.toString(), value));
    }
    return null;
  }

  static String? _extractId(dynamic value) {
    if (value is String && value.trim().isNotEmpty) {
      return value.trim();
    }
    return null;
  }
}
