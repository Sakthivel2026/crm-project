import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/call_log_entity.dart';
import '../../domain/repositories/calls_repository.dart';
import '../datasources/calls_remote_datasource.dart';

final callsRepositoryProvider = Provider<CallsRepository>((ref) {
  return CallsRepositoryImpl(
    remoteDataSource: ref.watch(callsRemoteDataSourceProvider),
  );
});

class CallsRepositoryImpl implements CallsRepository {
  CallsRepositoryImpl({required this._remoteDataSource});

  final CallsRemoteDataSource _remoteDataSource;

  @override
  Future<CallLogEntity> createCall(CreateCallParams params) async {
    final model = await _remoteDataSource.createCall(params);
    return model.toEntity();
  }

  @override
  Future<PaginatedCallsResult> getCalls(GetCallsParams params) async {
    final response = await _remoteDataSource.getCalls(params);
    return PaginatedCallsResult(
      calls: response.calls.map((m) => m.toEntity()).toList(),
      pagination: response.pagination.toEntity(),
    );
  }
}
