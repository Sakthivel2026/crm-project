import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/constants/api_endpoints.dart';
import '../../../../../core/error/app_exception.dart';
import '../../../../../core/error/dio_exception_mapper.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../leads/data/models/pagination_meta_model.dart';
import '../../domain/repositories/follow_ups_repository.dart';
import '../models/follow_up_model.dart';

final followUpsRemoteDataSourceProvider = Provider<FollowUpsRemoteDataSource>((
  ref,
) {
  return FollowUpsRemoteDataSourceImpl(dio: ref.watch(dioClientProvider));
});

class PaginatedFollowUpsResponseModel {
  const PaginatedFollowUpsResponseModel({
    required this.followUps,
    required this.pagination,
  });

  final List<FollowUpModel> followUps;
  final PaginationMetaModel pagination;
}

abstract interface class FollowUpsRemoteDataSource {
  Future<PaginatedFollowUpsResponseModel> getFollowUps(
    GetFollowUpsParams params,
  );

  Future<FollowUpModel> createFollowUp(CreateFollowUpParams params);

  Future<FollowUpModel> updateFollowUp(UpdateFollowUpParams params);

  Future<FollowUpModel> updateFollowUpStatus(UpdateFollowUpStatusParams params);

  Future<void> deleteFollowUp(String followUpId);
}

class FollowUpsRemoteDataSourceImpl implements FollowUpsRemoteDataSource {
  FollowUpsRemoteDataSourceImpl({required this._dio});

  final Dio _dio;

  @override
  Future<PaginatedFollowUpsResponseModel> getFollowUps(
    GetFollowUpsParams params,
  ) {
    return _execute(() async {
      final response = await _dio.get<dynamic>(
        ApiEndpoints.followUps,
        queryParameters: params.toQueryParameters(),
      );
      final data = _extractDataMap(response.data);

      final followUpsRaw = data['followUps'];
      final paginationRaw = data['pagination'];
      if (followUpsRaw is! List<dynamic> ||
          paginationRaw is! Map<String, dynamic>) {
        throw const FormatException('Invalid follow-ups list response payload');
      }

      final followUps = followUpsRaw.map((item) {
        if (item is! Map<String, dynamic>) {
          throw const FormatException('Invalid follow-up item in list payload');
        }
        return FollowUpModel.fromJson(item);
      }).toList();

      return PaginatedFollowUpsResponseModel(
        followUps: followUps,
        pagination: PaginationMetaModel.fromJson(paginationRaw),
      );
    });
  }

  @override
  Future<FollowUpModel> createFollowUp(CreateFollowUpParams params) {
    return _execute(() async {
      final body = params.toRequestBody();
      final response = await _dio.post<dynamic>(
        ApiEndpoints.followUps,
        data: body,
      );
      return _extractSingleFollowUp(response.data);
    });
  }

  @override
  Future<FollowUpModel> updateFollowUp(UpdateFollowUpParams params) {
    return _execute(() async {
      final body = params.toRequestBody();
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.followUpById(params.followUpId),
        data: body,
      );
      return _extractSingleFollowUp(response.data);
    });
  }

  @override
  Future<FollowUpModel> updateFollowUpStatus(
    UpdateFollowUpStatusParams params,
  ) {
    return _execute(() async {
      final body = params.toRequestBody();
      final response = await _dio.patch<dynamic>(
        ApiEndpoints.followUpStatus(params.followUpId),
        data: body,
      );
      return _extractSingleFollowUp(response.data);
    });
  }

  @override
  Future<void> deleteFollowUp(String followUpId) {
    return _execute(() async {
      final response = await _dio.delete<dynamic>(
        ApiEndpoints.followUpById(followUpId),
      );
      _extractDataMap(response.data);
    });
  }

  FollowUpModel _extractSingleFollowUp(dynamic rawResponse) {
    final data = _extractDataMap(rawResponse);
    final followUpRaw = data['followUp'];
    if (followUpRaw is! Map<String, dynamic>) {
      throw const FormatException('Missing followUp object in server response');
    }
    return FollowUpModel.fromJson(followUpRaw);
  }

  Future<T> _execute<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (e) {
      throw DioExceptionMapper.fromDioException(e);
    } on AppException {
      rethrow;
    } on FormatException catch (e) {
      throw ServerException('Unexpected server response format: ${e.message}');
    }
  }

  Map<String, dynamic> _extractDataMap(dynamic raw) {
    if (raw is! Map<String, dynamic>) {
      throw const FormatException('Expected JSON object response envelope');
    }
    final success = raw['success'];
    final data = raw['data'];
    if (success != true || data is! Map<String, dynamic>) {
      throw const FormatException(
        'Response envelope missing success=true/data',
      );
    }
    return data;
  }
}
