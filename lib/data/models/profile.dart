enum Gender { male, female, other }

class Profile {
  const Profile({
    required this.id,
    required this.phone,
    required this.fullName,
    required this.profileComplete,
    this.birthDate,
    this.gender,
    this.email,
    this.preferredBranchId,
    this.createdAt,
  });

  final String id;

  /// Digits only, e.g. `998917778899`.
  final String phone;
  final String fullName;
  final bool profileComplete;
  final String? birthDate; // YYYY-MM-DD
  final Gender? gender;
  final String? email;
  final String? preferredBranchId;
  final DateTime? createdAt;

  factory Profile.fromJson(Map<String, dynamic> j) => Profile(
    id: j['id'] as String,
    phone: j['phone'] as String? ?? '',
    fullName: j['fullName'] as String? ?? '',
    profileComplete: j['profileComplete'] as bool? ?? false,
    birthDate: j['birthDate'] as String?,
    gender: Gender.values.asNameMap()[j['gender']],
    email: j['email'] as String?,
    preferredBranchId: j['preferredBranchId'] as String?,
    createdAt: DateTime.tryParse(j['createdAt'] as String? ?? ''),
  );
}

/// Body for `PUT /me/profile`. That call is a full replacement: a null optional field clears it.
class ProfileInput {
  const ProfileInput({
    required this.fullName,
    this.birthDate,
    this.gender,
    this.email,
    this.preferredBranchId,
  });

  final String fullName;
  final String? birthDate;
  final Gender? gender;
  final String? email;
  final String? preferredBranchId;

  Map<String, dynamic> toJson() => {
    'fullName': fullName,
    if (birthDate != null) 'birthDate': birthDate,
    if (gender != null) 'gender': gender!.name,
    if (email != null) 'email': email,
    if (preferredBranchId != null) 'preferredBranchId': preferredBranchId,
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

class OtpRequestResult {
  const OtpRequestResult({
    required this.expiresInSeconds,
    required this.resendAfterSeconds,
  });

  final int expiresInSeconds;
  final int resendAfterSeconds;

  factory OtpRequestResult.fromJson(Map<String, dynamic> j) => OtpRequestResult(
    expiresInSeconds: (j['expiresInSeconds'] as num?)?.toInt() ?? 120,
    resendAfterSeconds: (j['resendAfterSeconds'] as num?)?.toInt() ?? 60,
  );
}
