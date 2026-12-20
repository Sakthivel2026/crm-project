import '../../../../../core/error/app_exception.dart';
import '../../../../../core/network/cancellation_token.dart';
import '../entities/lead_entity.dart';
import '../entities/lead_enums.dart';
import '../entities/paginated_lead_history_result.dart';
import '../entities/paginated_leads_result.dart';

class GetLeadsParams {
  const GetLeadsParams({
    this.page = 1,
    this.limit = 20,
    this.search,
    this.status,
    this.priority,
    this.customerId,
    this.cancelToken,
  });

  final int page;
  final int limit;
  final String? search;
  final LeadStatus? status;
  final LeadPriority? priority;
  final String? customerId;
  final CancellationToken? cancelToken;

  Map<String, dynamic> toQueryParameters() {
    final params = <String, dynamic>{'page': page, 'limit': limit};

    final trimmedSearch = search?.trim();
    if (trimmedSearch != null && trimmedSearch.isNotEmpty) {
      params['search'] = trimmedSearch;
    }
    if (status != null) {
      params['status'] = status!.apiValue;
    }
    if (priority != null) {
      params['priority'] = priority!.apiValue;
    }
    final trimmedCustomerId = customerId?.trim();
    if (trimmedCustomerId != null && trimmedCustomerId.isNotEmpty) {
      params['customerId'] = trimmedCustomerId;
    }

    return params;
  }
}

class GetLeadHistoryParams {
  const GetLeadHistoryParams({
    required this.leadId,
    this.page = 1,
    this.limit = 20,
  });

  final String leadId;
  final int page;
  final int limit;

  Map<String, dynamic> toQueryParameters() {
    return {'page': page, 'limit': limit};
  }
}

class UpdateLeadParams {
  const UpdateLeadParams({
    required this.leadId,
    this.status,
    this.priority,
    this.notes,
    this.clearNotes = false,
  });

  final String leadId;
  final LeadStatus? status;
  final LeadPriority? priority;
  final String? notes;
  final bool clearNotes;

  Map<String, dynamic> toRequestBody() {
    final body = <String, dynamic>{};

    if (status != null) {
      body['status'] = status!.apiValue;
    }
    if (priority != null) {
      body['priority'] = priority!.apiValue;
    }
    if (clearNotes) {
      body['notes'] = null;
    } else if (notes != null) {
      final trimmed = notes!.trim();
      if (trimmed.isNotEmpty) {
        body['notes'] = trimmed;
      }
    }

    if (body.isEmpty) {
      throw const ValidationException(
        'At least one field (status, priority, or notes) must be provided for update.',
      );
    }

    return body;
  }
}

abstract interface class LeadsRepository {
  Future<PaginatedLeadsResult> getLeads(GetLeadsParams params);

  Future<LeadEntity> getLeadById(String id);

  Future<PaginatedLeadHistoryResult> getLeadHistory(
    GetLeadHistoryParams params,
  );

  Future<LeadEntity> updateLead(UpdateLeadParams params);
}
