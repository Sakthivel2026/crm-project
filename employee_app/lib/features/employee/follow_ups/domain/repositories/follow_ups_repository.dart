import '../../../../../core/error/app_exception.dart';
import '../../../leads/domain/entities/paginated_leads_result.dart';
import '../entities/follow_up_entity.dart';
import '../entities/follow_up_status.dart';

class CreateFollowUpParams {
  const CreateFollowUpParams({
    required this.leadId,
    this.customerId,
    this.callLogId,
    required this.scheduledAt,
    this.notes,
  });

  final String leadId;
  final String? customerId;
  final String? callLogId;
  final DateTime scheduledAt;
  final String? notes;

  Map<String, dynamic> toRequestBody({DateTime? now}) {
    final trimmedLeadId = leadId.trim();
    if (trimmedLeadId.isEmpty) {
      throw const ValidationException('Lead ID is required.');
    }

    final reference = (now ?? DateTime.now()).toUtc();
    if (!scheduledAt.toUtc().isAfter(reference)) {
      throw const ValidationException(
        'Follow-up scheduled date and time must be in the future.',
      );
    }

    final body = <String, dynamic>{
      'leadId': trimmedLeadId,
      'scheduledAt': scheduledAt.toUtc().toIso8601String(),
    };

    final trimmedCustomerId = customerId?.trim();
    if (trimmedCustomerId != null && trimmedCustomerId.isNotEmpty) {
      body['customerId'] = trimmedCustomerId;
    }

    final trimmedCallLogId = callLogId?.trim();
    if (trimmedCallLogId != null && trimmedCallLogId.isNotEmpty) {
      body['callLogId'] = trimmedCallLogId;
    }

    if (notes != null) {
      final trimmedNotes = notes!.trim();
      if (trimmedNotes.length > 2000) {
        throw const ValidationException(
          'Follow-up notes cannot exceed 2000 characters.',
        );
      }
      if (trimmedNotes.isNotEmpty) {
        body['notes'] = trimmedNotes;
      }
    }

    return body;
  }
}

class GetFollowUpsParams {
  const GetFollowUpsParams({
    this.page = 1,
    this.limit = 20,
    this.search,
    this.status,
    this.leadId,
    this.customerId,
    this.dateFrom,
    this.dateTo,
    this.overdue,
  });

  final int page;
  final int limit;
  final String? search;
  final FollowUpStatus? status;
  final String? leadId;
  final String? customerId;
  final DateTime? dateFrom;
  final DateTime? dateTo;
  final bool? overdue;

  Map<String, dynamic> toQueryParameters() {
    final params = <String, dynamic>{'page': page, 'limit': limit};

    final trimmedSearch = search?.trim();
    if (trimmedSearch != null && trimmedSearch.isNotEmpty) {
      params['search'] = trimmedSearch;
    }
    if (status != null) {
      params['status'] = status!.apiValue;
    }
    final trimmedLeadId = leadId?.trim();
    if (trimmedLeadId != null && trimmedLeadId.isNotEmpty) {
      params['leadId'] = trimmedLeadId;
    }
    final trimmedCustomerId = customerId?.trim();
    if (trimmedCustomerId != null && trimmedCustomerId.isNotEmpty) {
      params['customerId'] = trimmedCustomerId;
    }
    if (dateFrom != null) {
      params['dateFrom'] = dateFrom!.toUtc().toIso8601String();
    }
    if (dateTo != null) {
      params['dateTo'] = dateTo!.toUtc().toIso8601String();
    }
    if (overdue != null) {
      params['overdue'] = overdue! ? 'true' : 'false';
    }

    return params;
  }
}

class UpdateFollowUpParams {
  const UpdateFollowUpParams({
    required this.followUpId,
    this.scheduledAt,
    this.status,
    this.notes,
    this.clearNotes = false,
  });

  final String followUpId;
  final DateTime? scheduledAt;
  final FollowUpStatus? status;
  final String? notes;
  final bool clearNotes;

  Map<String, dynamic> toRequestBody({DateTime? now}) {
    final body = <String, dynamic>{};

    if (scheduledAt != null) {
      final reference = (now ?? DateTime.now()).toUtc();
      if (!scheduledAt!.toUtc().isAfter(reference)) {
        throw const ValidationException(
          'Follow-up scheduled date and time must be in the future.',
        );
      }
      body['scheduledAt'] = scheduledAt!.toUtc().toIso8601String();
    }

    if (status != null) {
      body['status'] = status!.apiValue;
    }

    if (clearNotes) {
      body['notes'] = null;
    } else if (notes != null) {
      final trimmedNotes = notes!.trim();
      if (trimmedNotes.length > 2000) {
        throw const ValidationException(
          'Follow-up notes cannot exceed 2000 characters.',
        );
      }
      if (trimmedNotes.isNotEmpty) {
        body['notes'] = trimmedNotes;
      }
    }

    if (body.isEmpty) {
      throw const ValidationException(
        'At least one follow-up field must be updated.',
      );
    }

    return body;
  }
}

class UpdateFollowUpStatusParams {
  const UpdateFollowUpStatusParams({
    required this.followUpId,
    required this.status,
    this.scheduledAt,
    this.notes,
    this.clearNotes = false,
  });

  final String followUpId;
  final FollowUpStatus status;
  final DateTime? scheduledAt;
  final String? notes;
  final bool clearNotes;

  Map<String, dynamic> toRequestBody({DateTime? now}) {
    final body = <String, dynamic>{'status': status.apiValue};

    if (scheduledAt != null) {
      final reference = (now ?? DateTime.now()).toUtc();
      if (!scheduledAt!.toUtc().isAfter(reference)) {
        throw const ValidationException(
          'Follow-up scheduled date and time must be in the future.',
        );
      }
      body['scheduledAt'] = scheduledAt!.toUtc().toIso8601String();
    }

    if (clearNotes) {
      body['notes'] = null;
    } else if (notes != null) {
      final trimmedNotes = notes!.trim();
      if (trimmedNotes.length > 2000) {
        throw const ValidationException(
          'Follow-up notes cannot exceed 2000 characters.',
        );
      }
      if (trimmedNotes.isNotEmpty) {
        body['notes'] = trimmedNotes;
      }
    }

    return body;
  }
}

class PaginatedFollowUpsResult {
  const PaginatedFollowUpsResult({
    required this.followUps,
    required this.pagination,
  });

  final List<FollowUpEntity> followUps;
  final PaginationMeta pagination;
}

abstract interface class FollowUpsRepository {
  Future<PaginatedFollowUpsResult> getFollowUps(GetFollowUpsParams params);

  Future<FollowUpEntity> createFollowUp(CreateFollowUpParams params);

  Future<FollowUpEntity> updateFollowUp(UpdateFollowUpParams params);

  Future<FollowUpEntity> updateFollowUpStatus(
    UpdateFollowUpStatusParams params,
  );

  Future<void> deleteFollowUp(String followUpId);
}
