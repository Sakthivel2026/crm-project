import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/repositories/follow_ups_repository_impl.dart';
import '../../domain/usecases/create_follow_up_usecase.dart';
import '../../domain/usecases/delete_follow_up_usecase.dart';
import '../../domain/usecases/get_follow_ups_usecase.dart';
import '../../domain/usecases/update_follow_up_status_usecase.dart';
import '../../domain/usecases/update_follow_up_usecase.dart';

final getFollowUpsUseCaseProvider = Provider<GetFollowUpsUseCase>((ref) {
  return GetFollowUpsUseCase(ref.watch(followUpsRepositoryProvider));
});

final createFollowUpUseCaseProvider = Provider<CreateFollowUpUseCase>((ref) {
  return CreateFollowUpUseCase(ref.watch(followUpsRepositoryProvider));
});

final updateFollowUpUseCaseProvider = Provider<UpdateFollowUpUseCase>((ref) {
  return UpdateFollowUpUseCase(ref.watch(followUpsRepositoryProvider));
});

final updateFollowUpStatusUseCaseProvider =
    Provider<UpdateFollowUpStatusUseCase>((ref) {
      return UpdateFollowUpStatusUseCase(
        ref.watch(followUpsRepositoryProvider),
      );
    });

final deleteFollowUpUseCaseProvider = Provider<DeleteFollowUpUseCase>((ref) {
  return DeleteFollowUpUseCase(ref.watch(followUpsRepositoryProvider));
});
