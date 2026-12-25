import 'package:flutter_bloc/flutter_bloc.dart';

import '../models/user_profile.dart';
import '../repositories/profile_repository.dart';
import 'profile_state.dart';

class ProfileCubit extends Cubit<ProfileState> {
  final ProfileRepository profileRepository;

  ProfileCubit({
    required this.profileRepository,
  }) : super(const ProfileInitial());

  Future<void> loadProfile() async {
    emit(const ProfileLoading());

    try {
      final profile = await profileRepository.getMyProfile();

      if (profile == null) {
        emit(const ProfileNotCreated());
      } else {
        emit(ProfileLoaded(profile));
      }
    } catch (error) {
      emit(ProfileFailure(error.toString()));
    }
  }

  Future<void> refreshProfileQuietly() async {
    try {
      final profile = await profileRepository.getMyProfile();
      if (profile != null && !isClosed) emit(ProfileLoaded(profile));
    } catch (_) {
      // Keep the visible profile if a background refresh fails.
    }
  }

  Future<void> saveProfile(UserProfile profile) async {
  final savedProfile =
      await profileRepository.saveProfile(profile);

  emit(ProfileLoaded(savedProfile));
  }
}