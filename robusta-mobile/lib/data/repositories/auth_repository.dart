import '../../core/api/api_client.dart';
import '../../core/api/token_storage.dart';
import '../models/profile.dart';

class AuthRepository {
  AuthRepository(this._api, this._tokens);

  final ApiClient _api;
  final TokenStorage _tokens;

  Future<bool> get hasToken async => (await _tokens.read()) != null;

  /// `POST /auth/guest`: no credentials. Stores the guest token. Limited to 30 an hour per IP (`429`).
  Future<GuestSession> guest() async {
    final session = GuestSession.fromJson(
      await _api.post('/auth/guest', auth: false),
    );
    await _tokens.write(session.token);
    return session;
  }

  /// `GET /session`: whether the stored token is a guest's or a customer's. `401` when it expired.
  Future<SessionInfo> session() async =>
      SessionInfo.fromJson(await _api.get('/session'));

  /// Throws [ApiException] with `429` (see `retryAfterSec`) when rate limited.
  Future<OtpRequestResult> requestOtp(String phone) async =>
      OtpRequestResult.fromJson(
        await _api.post(
          '/auth/otp/request',
          body: {'phone': phone},
          auth: false,
        ),
      );

  /// Verifies the code, stores the token, and returns the session. First use creates the account.
  /// The stored guest token goes along as the Bearer header, so the guest's cart and past orders
  /// move into the account (the server ignores a missing or invalid one).
  /// Throws [ApiException] with `OTP_INCORRECT` (`attemptsLeft`) or `OTP_EXPIRED`.
  Future<AuthSession> verifyOtp(String phone, String code) async {
    final session = AuthSession.fromJson(
      await _api.post('/auth/otp/verify', body: {'phone': phone, 'code': code}),
    );
    await _tokens.write(session.token);
    return session;
  }

  /// Revokes every token for the account on all devices. The local token is cleared even if the call fails.
  Future<void> logout() async {
    try {
      await _api.post('/auth/logout');
    } finally {
      await _tokens.clear();
    }
  }
}
