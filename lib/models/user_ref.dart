/// Minimal user reference embedded in reservation responses
/// (`{id, display_name}`), per the backend `UserRefSerializer`.
class UserRef {
  const UserRef({
    required this.id,
    required this.displayName,
    this.whatsappNumber,
  });

  final int id;
  final String displayName;
  final String? whatsappNumber;

  factory UserRef.fromJson(Map<String, dynamic> json) {
    return UserRef(
      id: json['id'] as int,
      displayName: (json['display_name'] as String?) ?? '',
      whatsappNumber: json['whatsapp_number'] as String?,
    );
  }
}
