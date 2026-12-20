import '../repositories/follow_ups_repository.dart';

class DeleteFollowUpUseCase {
  const DeleteFollowUpUseCase(this._repository);

  final FollowUpsRepository _repository;

  Future<void> call(String followUpId) {
    return _repository.deleteFollowUp(followUpId);
  }
}
