import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/profile.dart';
import 'providers.dart';

/// Where the "Recommended app flow" in docs/mobile-api.md says the user belongs.
enum SessionStatus {
  /// Launch: a stored token is being checked with `GET /me`.
  unknown,

  /// No token, or it expired: phone + OTP screens.
  signedOut,

  /// Signed in but `profileComplete` is false: profile screen.
  needsProfile,

  /// Home / menu.
  signedIn,
}

class SessionState {
  const SessionState(this.status, [this.profile]);

  final SessionStatus status;
  final Profile? profile;
}

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() => const SessionState(SessionStatus.unknown);

  /// Step 1 of the flow. Call once at launch.
  Future<void> bootstrap() async {
    if (!await ref.read(authRepositoryProvider).hasToken) {
      state = const SessionState(SessionStatus.signedOut);
      return;
    }
    try {
      _setProfile(await ref.read(profileRepositoryProvider).me());
    } on ApiException catch (e) {
      // 401 already cleared the token and moved us to signedOut. Any other failure
      // (offline, 5xx) must not sign the user out: rethrow so the UI can offer a retry.
      if (!e.isUnauthorized) rethrow;
    }
  }

  /// After a successful `POST /auth/otp/verify`. Route on `profileComplete`, not `isNewUser`.
  void signedInWith(AuthSession session) => _setProfile(session.profile);

  Future<void> saveProfile(ProfileInput input) async =>
      _setProfile(await ref.read(profileRepositoryProvider).save(input));

  Future<void> signOut() async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } finally {
      state = const SessionState(SessionStatus.signedOut);
    }
  }

  Future<void> deleteAccount() async {
    await ref.read(profileRepositoryProvider).deleteAccount();
    state = const SessionState(SessionStatus.signedOut);
  }

  /// A request returned 401 after sign-in: clear everything and return to the phone screen.
  void expired() => state = const SessionState(SessionStatus.signedOut);

  void _setProfile(Profile p) => state = SessionState(
    p.profileComplete ? SessionStatus.signedIn : SessionStatus.needsProfile,
    p,
  );
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
