import '../repositories/follow_ups_repository.dart';

class GetFollowUpsUseCase {
  const GetFollowUpsUseCase(this._repository);

  final FollowUpsRepository _repository;

  Future<PaginatedFollowUpsResult> call(GetFollowUpsParams params) {
    return _repository.getFollowUps(params);
  }
}
