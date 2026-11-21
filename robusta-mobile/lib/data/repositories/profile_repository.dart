import '../../core/api/api_client.dart';
import '../../core/api/token_storage.dart';
import '../models/profile.dart';

class ProfileRepository {
  ProfileRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  Future<Profile> me() async => Profile.fromJson(await _api.get('/me'));

  /// Full replacement: optional fields left null are cleared on the server.
  Future<Profile> save(ProfileInput input) async =>
      Profile.fromJson(await _api.put('/me/profile', body: input.toJson()));

  /// Deletes the account; the token stops working, so the local copy is dropped too.
  Future<void> deleteAccount() async {
    await _api.delete('/me');
    await _tokens.clear();
  }
}
