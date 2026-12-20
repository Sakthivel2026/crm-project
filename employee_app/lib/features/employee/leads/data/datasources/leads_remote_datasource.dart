import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/cancellation_token.dart';
import '../../../../../core/network/dio_client.dart';
import '../../domain/repositories/leads_repository.dart';
import '../models/lead_history_model.dart';
import '../models/lead_model.dart';
import '../models/pagination_meta_model.dart';

final leadsRemoteDataSourceProvider = Provider<LeadsRemoteDataSource>((ref) {
  return LeadsRemoteDataSourceImpl(dio: ref.watch(dioClientProvider));
});

class PaginatedLeadsResponseModel {
  const PaginatedLeadsResponseModel({
    required this.leads,
    required this.pagination,
  });

  final List<LeadModel> leads;
  final PaginationMetaModel pagination;
}

class PaginatedLeadHistoryResponseModel {
  const PaginatedLeadHistoryResponseModel({
    required this.lead,
    required this.history,
    required this.pagination,
  });

  final LeadHistoryLeadSnapshotModel lead;
  final List<LeadHistoryEntryModel> history;
  final PaginationMetaModel pagination;
}

abstract interface class LeadsRemoteDataSource {
  Future<PaginatedLeadsResponseModel> getLeads(GetLeadsParams params);

  Future<LeadModel> getLeadById(String id);

  Future<PaginatedLeadHistoryResponseModel> getLeadHistory(
    GetLeadHistoryParams params,
  );

  Future<LeadModel> updateLead(UpdateLeadParams params);
}

class LeadsRemoteDataSourceImpl implements LeadsRemoteDataSource {
  LeadsRemoteDataSourceImpl({required this._dio});

  final Dio _dio;

  @override
  Future<PaginatedLeadsResponseModel> getLeads(GetLeadsParams params) {
    return _execute(() async {
      final token = params.cancelToken;
      if (token?.isCancelled == true) {
        throw const RequestCancelledException();
      }

      CancelToken? dioCancelToken;
      CancellationListener? listener;
      if (token != null) {
        dioCancelToken = CancelToken();
        listener = (reason) {
          if (!dioCancelToken!.isCancelled) {
            dioCancelToken.cancel(reason);
          }
        };
        token.addListener(listener);
      }

      try {
        final response = await _dio.get<dynamic>(
          ApiEndpoints.leads,
          queryParameters: params.toQueryParameters(),
          cancelToken: dioCancelToken,
        );
        final data = _extractDataMap(response.data);

        final leadsRaw = data['leads'];
        final paginationRaw = data['pagination'];
        if (leadsRaw is! List<dynamic> ||
            paginationRaw is! Map<String, dynamic>) {
          throw const FormatException('Invalid leads list response payload');
        }

        final leads = leadsRaw.map((item) {
          if (item is! Map<String, dynamic>) {
            throw const FormatException('Invalid lead item in list payload');
          }
          return LeadModel.fromJson(item);
        }).toList();

        return PaginatedLeadsResponseModel(
          leads: leads,
          pagination: PaginationMetaModel.fromJson(paginationRaw),
        );
      } finally {
        if (token != null && listener != null) {
          token.removeListener(listener);
        }
      }
    });
  }

  @override
  Future<LeadModel> getLeadById(String id) {
    return _execute(() async {
      final response = await _dio.get<dynamic>(ApiEndpoints.leadById(id));
      final data = _extractDataMap(response.data);
      final leadRaw = data['lead'];
      if (leadRaw is! Map<String, dynamic>) {
        throw const FormatException('Missing lead object in server response');
      }
      return LeadModel.fromJson(leadRaw);
    });
  }

  @override
  Future<PaginatedLeadHistoryResponseModel> getLeadHistory(
    GetLeadHistoryParams params,
  ) {
    return _execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.leadHistory(params.leadId),
        queryParameters: params.toQueryParameters(),
      );
      final data = _extractDataMap(response.data);

      final leadRaw = data['lead'];
      final historyRaw = data['history'];
      final paginationRaw = data['pagination'];
      if (leadRaw is! Map<String, dynamic> ||
          historyRaw is! List<dynamic> ||
          paginationRaw is! Map<String, dynamic>) {
        throw const FormatException('Invalid lead history response payload');
      }

      final history = historyRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid history item in payload');
        }
        return LeadHistoryEntryModel.fromJson(item);
      }).toList();

      return PaginatedLeadHistoryResponseModel(
        lead: LeadHistoryLeadSnapshotModel.fromJson(leadRaw),
        history: history,
        pagination: PaginationMetaModel.fromJson(paginationRaw),
      );
    });
  }

  @override
  Future<LeadModel> updateLead(UpdateLeadParams params) {
    return _execute(() async {
      final body = params.toRequestBody();
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.leadById(params.leadId),
        data: body,
      );
      final data = _extractDataMap(response.data);
      final leadRaw = data['lead'];
      if (leadRaw is! Map<String, dynamic>) {
        throw const FormatException('Missing updated lead object in response');
      }
      return LeadModel.fromJson(leadRaw);
    });
  }

  Future<T> _execute<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on AppException {
      rethrow;
    } on DioException catch (e) {
      throw DioExceptionMapper.fromDioException(e);
    } on FormatException catch (e) {
      throw ServerException(e.message);
    }
  }

  Map<String, dynamic> _extractEnvelope(dynamic body) {
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const ServerException('Unexpected response format from server.');
    }
    return body;
  }

  Map<String, dynamic> _extractDataMap(dynamic body) {
    final envelope = _extractEnvelope(body);
    final data = envelope['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerException('Missing data payload in server response.');
    }
    return data;
  }
}
