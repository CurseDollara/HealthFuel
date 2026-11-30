import '../api/api_client.dart';
import '../models/user_profile.dart';

class ProfileRepository {
  final ApiClient apiClient;

  ProfileRepository({
    required this.apiClient,
  });

  Future<UserProfile?> getMyProfile() async {
    try {
      final response = await apiClient.get(
        '/profile/me',
        authorized: true,
      );

      return UserProfile.fromJson(response);
    } on ApiException catch (error) {
      if (error.statusCode == 404) {
        return null;
      }

      rethrow;
    }
  }

  Future<UserProfile> saveProfile(UserProfile profile) async {
    final response = await apiClient.put(
      '/profile/me',
      authorized: true,
      body: profile.toJson(),
    );

    return UserProfile.fromJson(response);
  }
}