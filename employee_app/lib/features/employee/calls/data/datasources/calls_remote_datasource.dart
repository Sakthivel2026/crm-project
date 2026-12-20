import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../leads/data/models/pagination_meta_model.dart';
import '../../domain/repositories/calls_repository.dart';
import '../models/call_log_model.dart';

final callsRemoteDataSourceProvider = Provider<CallsRemoteDataSource>((ref) {
  return CallsRemoteDataSourceImpl(dio: ref.watch(dioClientProvider));
});

class PaginatedCallsResponseModel {
  const PaginatedCallsResponseModel({
    required this.calls,
    required this.pagination,
  });

  final List<CallLogModel> calls;
  final PaginationMetaModel pagination;
}

abstract interface class CallsRemoteDataSource {
  Future<CallLogModel> createCall(CreateCallParams params);

  Future<PaginatedCallsResponseModel> getCalls(GetCallsParams params);
}

class CallsRemoteDataSourceImpl implements CallsRemoteDataSource {
  CallsRemoteDataSourceImpl({required this._dio});

  final Dio _dio;

  @override
  Future<CallLogModel> createCall(CreateCallParams params) {
    return _execute(() async {
      final body = params.toRequestBody();
      final response = await _dio.post<dynamic>(ApiEndpoints.calls, data: body);
      final data = _extractDataMap(response.data);
      final callRaw = data['call'];
      if (callRaw is! Map<String, dynamic>) {
        throw const FormatException('Missing call object in server response');
      }
      return CallLogModel.fromJson(callRaw);
    });
  }

  @override
  Future<PaginatedCallsResponseModel> getCalls(GetCallsParams params) {
    return _execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.calls,
        queryParameters: params.toQueryParameters(),
      );
      final data = _extractDataMap(response.data);

      final callsRaw = data['calls'];
      final paginationRaw = data['pagination'];
      if (callsRaw is! List<dynamic> ||
          paginationRaw is! Map<String, dynamic>) {
        throw const FormatException('Invalid calls list response payload');
      }

      final calls = callsRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid call item in list payload');
        }
        return CallLogModel.fromJson(item);
      }).toList();

      return PaginatedCallsResponseModel(
        calls: calls,
        pagination: PaginationMetaModel.fromJson(paginationRaw),
      );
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

  Map<String, dynamic> _extractDataMap(dynamic body) {
    if (body is! Map<String, dynamic> || body['success'] != true) {
      throw const ServerException('Unexpected response format from server.');
    }
    final data = body['data'];
    if (data is! Map<String, dynamic>) {
      throw const ServerException('Missing data payload in server response.');
    }
    return data;
  }
}
