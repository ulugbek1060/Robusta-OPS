import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/api/api_exception.dart';
import '../data/models.dart';
import 'providers.dart';

enum SessionStatus {
  /// Launch: a stored session is being checked.
  checking,
  signedOut,
  signedIn,
}

class SessionState {
  const SessionState(this.status, {this.staff, this.expired = false});

  final SessionStatus status;
  final StaffSession? staff;

  /// Signed out because the server refused the session, not by the worker:
  /// the sign-in screen says so.
  final bool expired;
}

class SessionController extends Notifier<SessionState> {
  @override
  SessionState build() => const SessionState(SessionStatus.checking);

  /// At launch: resume a stored session if the server still accepts it.
  /// Offline or a 5xx rethrows, so the gate can offer a retry instead of
  /// throwing a good session away.
  Future<void> bootstrap() async {
    state = const SessionState(SessionStatus.checking);
    if (await ref.read(sessionStoreProvider).read() == null) {
      state = const SessionState(SessionStatus.signedOut);
      return;
    }
    try {
      state = SessionState(
        SessionStatus.signedIn,
        staff: await ref.read(repoProvider).me(),
      );
    } on ApiException catch (e) {
      if (!e.isUnauthorized) rethrow;
      state = const SessionState(SessionStatus.signedOut);
    }
  }

  static const _rememberKey = 'remember_me';
  static const _phoneKey = 'remembered_phone';

  /// The sign-in screen's "Remember me" box: on unless the worker turned it off.
  bool get rememberMe => ref.read(prefsProvider).getBool(_rememberKey) ?? true;

  /// The phone number from the last remembered sign-in, to pre-fill the form.
  String? get rememberedPhone => ref.read(prefsProvider).getString(_phoneKey);

  /// With [remember] off the session lives in memory only (closing the app
  /// signs out) and the phone number is not kept either.
  Future<void> login(
    String phone,
    String password, {
    required bool remember,
  }) async {
    await ref.read(sessionStoreProvider).setPersistent(remember);
    final staff = await ref.read(repoProvider).login(phone, password);
    final prefs = ref.read(prefsProvider);
    await prefs.setBool(_rememberKey, remember);
    if (remember) {
      await prefs.setString(_phoneKey, phone);
    } else {
      await prefs.remove(_phoneKey);
    }
    state = SessionState(SessionStatus.signedIn, staff: staff);
  }

  Future<void> logout() async {
    try {
      await ref.read(repoProvider).logout();
    } catch (_) {
      // Signing out works offline too: the cookie is dropped locally either way.
    } finally {
      await ref.read(sessionStoreProvider).clear();
      state = const SessionState(SessionStatus.signedOut);
    }
  }

  /// A request came back 401: the session expired, or the owner deactivated
  /// this worker or archived the branch.
  void expired() {
    if (state.status == SessionStatus.signedIn) {
      state = const SessionState(SessionStatus.signedOut, expired: true);
    }
  }
}

final sessionProvider = NotifierProvider<SessionController, SessionState>(
  SessionController.new,
);
