import '../../../core/state/submit_cubit.dart';
import '../data/profile.dart';
import '../data/profile_repository.dart';

class ProfileFormCubit extends SubmitCubit<Profile> {
  ProfileFormCubit(this._repository);

  final ProfileRepository _repository;

  Future<void> save(ProfileInput input) => run(() => _repository.save(input));
}
