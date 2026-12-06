/// Minimal user reference embedded in reservation responses
/// (`{id, display_name}`), per the backend `UserRefSerializer`.
class UserRef {
  const UserRef({required this.id, required this.displayName});

  final int id;
  final String displayName;

  factory UserRef.fromJson(Map<String, dynamic> json) {
    return UserRef(
      id: json['id'] as int,
      displayName: (json['display_name'] as String?) ?? '',
    );
  }
}
