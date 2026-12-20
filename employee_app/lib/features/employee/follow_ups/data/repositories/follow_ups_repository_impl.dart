import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../domain/entities/follow_up_entity.dart';
import '../../domain/repositories/follow_ups_repository.dart';
import '../datasources/follow_ups_remote_datasource.dart';

final followUpsRepositoryProvider = Provider<FollowUpsRepository>((ref) {
  return FollowUpsRepositoryImpl(
    remoteDataSource: ref.watch(followUpsRemoteDataSourceProvider),
  );
});

class FollowUpsRepositoryImpl implements FollowUpsRepository {
  FollowUpsRepositoryImpl({required this._remoteDataSource});

  final FollowUpsRemoteDataSource _remoteDataSource;

  @override
  Future<PaginatedFollowUpsResult> getFollowUps(
    GetFollowUpsParams params,
  ) async {
    final result = await _remoteDataSource.getFollowUps(params);
    return PaginatedFollowUpsResult(
      followUps: result.followUps.map((model) => model.toEntity()).toList(),
      pagination: result.pagination.toEntity(),
    );
  }

  @override
  Future<FollowUpEntity> createFollowUp(CreateFollowUpParams params) async {
    final model = await _remoteDataSource.createFollowUp(params);
    return model.toEntity();
  }

  @override
  Future<FollowUpEntity> updateFollowUp(UpdateFollowUpParams params) async {
    final model = await _remoteDataSource.updateFollowUp(params);
    return model.toEntity();
  }

  @override
  Future<FollowUpEntity> updateFollowUpStatus(
    UpdateFollowUpStatusParams params,
  ) async {
    final model = await _remoteDataSource.updateFollowUpStatus(params);
    return model.toEntity();
  }

  @override
  Future<void> deleteFollowUp(String followUpId) {
    return _remoteDataSource.deleteFollowUp(followUpId);
  }
}
