import '../../../../../core/error/app_exception.dart';
import '../../../leads/domain/entities/paginated_leads_result.dart';
import '../entities/call_log_entity.dart';
import '../entities/call_outcome.dart';

class CreateCallParams {
  const CreateCallParams({
    this.leadId,
    this.customerId,
    this.phoneNumber,
    required this.outcome,
    this.durationSeconds = 0,
    this.notes,
    this.calledAt,
  });

  final String? leadId;
  final String? customerId;
  final String? phoneNumber;
  final CallOutcome outcome;
  final int durationSeconds;
  final String? notes;
  final DateTime? calledAt;

  Map<String, dynamic> toRequestBody() {
    final trimmedPhone = phoneNumber?.trim();
    final trimmedLeadId = leadId?.trim();
    final trimmedCustomerId = customerId?.trim();

    if ((trimmedPhone == null || trimmedPhone.isEmpty) &&
        (trimmedLeadId == null || trimmedLeadId.isEmpty) &&
        (trimmedCustomerId == null || trimmedCustomerId.isEmpty)) {
      throw const ValidationException(
        'Either phone number, lead ID, or customer ID is required.',
      );
    }

    if (durationSeconds < 0 || durationSeconds > 86400) {
      throw const ValidationException(
        'Call duration must be between 0 and 86400 seconds.',
      );
    }

    final body = <String, dynamic>{
      'outcome': outcome.apiValue,
      'durationSeconds': durationSeconds,
    };

    if (trimmedPhone != null && trimmedPhone.isNotEmpty) {
      body['phoneNumber'] = trimmedPhone;
    }
    if (trimmedLeadId != null && trimmedLeadId.isNotEmpty) {
      body['leadId'] = trimmedLeadId;
    }
    if (trimmedCustomerId != null && trimmedCustomerId.isNotEmpty) {
      body['customerId'] = trimmedCustomerId;
    }
    if (notes != null) {
      final trimmedNotes = notes!.trim();
      if (trimmedNotes.length > 2000) {
        throw const ValidationException(
          'Call notes must not exceed 2000 characters.',
        );
      }
      if (trimmedNotes.isNotEmpty) {
        body['notes'] = trimmedNotes;
      }
    }
    if (calledAt != null) {
      body['calledAt'] = calledAt!.toUtc().toIso8601String();
    }

    return body;
  }
}

class GetCallsParams {
  const GetCallsParams({
    this.page = 1,
    this.limit = 20,
    this.leadId,
    this.outcome,
  });

  final int page;
  final int limit;
  final String? leadId;
  final CallOutcome? outcome;

  Map<String, dynamic> toQueryParameters() {
    final params = <String, dynamic>{'page': page, 'limit': limit};

    final trimmedLeadId = leadId?.trim();
    if (trimmedLeadId != null && trimmedLeadId.isNotEmpty) {
      params['leadId'] = trimmedLeadId;
    }
    if (outcome != null) {
      params['outcome'] = outcome!.apiValue;
    }

    return params;
  }
}

class PaginatedCallsResult {
  const PaginatedCallsResult({required this.calls, required this.pagination});

  final List<CallLogEntity> calls;
  final PaginationMeta pagination;
}

abstract interface class CallsRepository {
  Future<CallLogEntity> createCall(CreateCallParams params);

  Future<PaginatedCallsResult> getCalls(GetCallsParams params);
}
