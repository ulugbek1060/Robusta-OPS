/// Phone number, name and date of birth, and nothing else — see docs/mobile-profile-changes.md.
class Profile {
  const Profile({
    required this.id,
    required this.phone,
    required this.fullName,
    required this.profileComplete,
    this.birthDate,
    this.createdAt,
  });

  final String id;

  /// Digits only, e.g. `998917778899`.
  final String phone;
  final String fullName;

  /// `true` once both [fullName] and [birthDate] are set.
  final bool profileComplete;
  final String? birthDate; // YYYY-MM-DD
  final DateTime? createdAt;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'] as String,
    phone: j['phone'] as String? ?? '',
    fullName: j['fullName'] as String? ?? '',
    profileComplete: j['profileComplete'] as bool? ?? false,
    birthDate: j['birthDate'] as String?,
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

/// Body for `PUT /me/profile`. Both fields are required; any other field sent is ignored.
class ProfileInput {
  const ProfileInput({required this.fullName, required this.birthDate});

  final String fullName;

  /// `YYYY-MM-DD`, no time or time zone.
  final String birthDate;

  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    'birthDate': birthDate,
  };
}

class AuthSession {
  const AuthSession({
    required this.token,
    required this.expiresIn,
    required this.isNewUser,
    required this.profile,
  });

  final String token;

  /// Seconds; tokens last 30 days and cannot be refreshed.
  final int expiresIn;
  final bool isNewUser;
  final Profile profile;

  bool get profileComplete => profile.profileComplete;

  factory AuthSession.fromJson(Map<String, dynamic> j) => AuthSession(
    token: j['token'] as String,
    expiresIn: (j['expiresIn'] as num?)?.toInt() ?? 0,
    isNewUser: j['isNewUser'] as bool? ?? false,
    profile: Profile.fromJson(j['profile'] as Map<String, dynamic>),
  );
}

/// `POST /auth/guest`: a token that unlocks the cart and orders without an account.
class GuestSession {
  const GuestSession({required this.token, required this.guestId});

  final String token;
  final String guestId;

  factory GuestSession.fromJson(Map<String, dynamic> j) => GuestSession(
    token: j['token'] as String,
    guestId: j['guestId'] as String? ?? '',
  );
}

/// `GET /session`: who the stored token belongs to. [profile] is set only for a customer.
class SessionInfo {
  const SessionInfo({this.profile});

  final Profile? profile;

  bool get isGuest => profile == null;

  factory SessionInfo.fromJson(Map<String, dynamic> j) {
    final profile = j['profile'];
    return SessionInfo(
      profile: j['kind'] == 'customer' && profile is Map<String, dynamic>
          ? Profile.fromJson(profile)
          : null,
    );
  }
}

class OtpRequestResult {
  const OtpRequestResult({
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
    this.devCode,
  });

  final int expiresInSeconds;
  final int resendAfterSeconds;

  /// Only present on the dev server (`SMS_PROVIDER=console`); absent in production.
  /// Debug builds may use it to prefill the OTP input; release builds must never read it.
  final String? devCode;

  factory OtpRequestResult.fromJson(Map<String, dynamic> j) => OtpRequestResult(
    expiresInSeconds: (j['expiresInSeconds'] as num?)?.toInt() ?? 120,
    resendAfterSeconds: (j['resendAfterSeconds'] as num?)?.toInt() ?? 60,
    devCode: j['devCode'] as String?,
  );
}
