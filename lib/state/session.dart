import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models/profile.dart';
import 'providers.dart';

/// Where the "Recommended app flow" in docs/mobile-api.md says the user belongs.
enum SessionStatus {
  /// Launch, or between tokens: a stored token is being checked, or a guest token fetched.
  unknown,

  /// Browsing and ordering with a guest token. No account, no profile, no points.
  guest,

  /// Signed in but `profileComplete` is false: profile screen.
  needsProfile,

  /// Signed in with a complete profile.
  signedIn,
}

class SessionState {
  const SessionState(this.status, {this.profile, this.guestId});

  final SessionStatus status;
  final Profile? profile;

  /// Only known for a guest token fetched in this run; not returned by `GET /session`.
  final String? guestId;

  bool get isGuest => status == SessionStatus.guest;

  /// The token can use the cart and orders: a guest, or a customer with a complete profile.
  bool get canShop =>
      status == SessionStatus.guest || status == SessionStatus.signedIn;

  /// Changes whenever the token belongs to someone else, so per-person data reloads.
  String? get identity => profile?.id ?? guestId;
}

class SessionController extends Notifier<SessionState> {
  Future<void>? _fetchingGuest;

  @override
  SessionState build() => const SessionState(SessionStatus.unknown);

  /// Steps 1 and 2 of the flow. Call at launch, and again whenever the status falls back to
  /// [SessionStatus.unknown] (the token was revoked, or the user signed out).
  Future<void> bootstrap() async {
    final auth = ref.read(authRepositoryProvider);
    if (!await auth.hasToken) return _becomeGuest();
    try {
      final info = await auth.session();
      state = info.profile == null
          ? const SessionState(SessionStatus.guest)
          : _withProfile(info.profile!);
    } on ApiException catch (e) {
      // A 401 means the token expired: forget it (the client already did) and start over as a guest.
      // Any other failure (offline, 5xx) must not throw the session away: rethrow so the UI can offer a retry.
      if (!e.isUnauthorized) rethrow;
      await _becomeGuest();
    }
  }

  /// `POST /auth/guest`, once. Concurrent callers share the request.
  Future<void> _becomeGuest() {
    final inFlight = _fetchingGuest;
    if (inFlight != null) return inFlight;
    final fetch = () async {
      final guest = await ref.read(authRepositoryProvider).guest();
      state = SessionState(SessionStatus.guest, guestId: guest.guestId);
    }().whenComplete(() => _fetchingGuest = null);
    return _fetchingGuest = fetch;
  }

  /// After a successful `POST /auth/otp/verify`. Route on `profileComplete`, not `isNewUser`.
  void signedInWith(AuthSession session) =>
      state = _withProfile(session.profile);

  Future<void> saveProfile(ProfileInput input) async => state = _withProfile(
    await ref.read(profileRepositoryProvider).save(input),
  );

  /// Pull-to-refresh on the profile: re-reads `GET /auth/session` for the
  /// latest name and phone. A guest has nothing to re-read. A failure throws
  /// and leaves the session as it was (a 401 is handled by the client).
  Future<void> refreshProfile() async {
    if (state.profile == null) return;
    final info = await ref.read(authRepositoryProvider).session();
    final p = info.profile;
    if (p != null && state.profile != null) state = _withProfile(p);
  }

  /// Revokes the account's tokens, then falls back to `unknown` so the gate fetches a fresh guest token.
  Future<void> signOut() async {
    try {
      await ref.read(authRepositoryProvider).logout();
    } finally {
      state = const SessionState(SessionStatus.unknown);
    }
  }

  Future<void> deleteAccount() async {
    await ref.read(profileRepositoryProvider).deleteAccount();
    state = const SessionState(SessionStatus.unknown);
  }

  /// A request returned 401: the token expired or was revoked and is already cleared.
  /// The gate sees `unknown` and gets a new guest token.
  void expired() => state = const SessionState(SessionStatus.unknown);

  /// A cart/order call returned `403 PROFILE_INCOMPLETE` although the cached profile looked
  /// complete (e.g. a rule change on the server, like docs/mobile-profile-changes.md making
  /// birth date required). Falls back to the profile screen; the token is still good.
  void profileIncomplete() {
    final p = state.profile;
    if (p != null) state = SessionState(SessionStatus.needsProfile, profile: p);
  }

  SessionState _withProfile(Profile p) => SessionState(
    p.profileComplete ? SessionStatus.signedIn : SessionStatus.needsProfile,
    profile: p,
  );
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
