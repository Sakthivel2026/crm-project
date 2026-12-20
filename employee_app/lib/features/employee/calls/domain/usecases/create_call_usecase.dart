import '../entities/call_log_entity.dart';
import '../repositories/calls_repository.dart';

class CreateCallUseCase {
  const CreateCallUseCase(this._repository);

  final CallsRepository _repository;

  Future<CallLogEntity> call(CreateCallParams params) {
    return _repository.createCall(params);
  }
}
