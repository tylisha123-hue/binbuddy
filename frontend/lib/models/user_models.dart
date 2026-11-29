class AppUser {
  const AppUser({
    required this.id,
    required this.displayName,
    required this.role,
    this.email,
  });

  final String id;
  final String displayName;
  final String role; // user | collector | admin
  final String? email;

  bool get isCollector => role == 'collector';

  factory AppUser.fromJson(Map<String, dynamic> json) => AppUser(
        id: json['id'] as String,
        displayName: json['display_name'] as String? ?? '',
        role: json['role'] as String? ?? 'user',
        email: json['email'] as String?,
      );
}

class PointsSummary {
  const PointsSummary({required this.balance, required this.recent});

  final int balance;
  final List<PointsEntry> recent;

  factory PointsSummary.fromJson(Map<String, dynamic> json) => PointsSummary(
        balance: (json['balance'] as num?)?.toInt() ?? 0,
        recent: [
          for (final e in (json['recent'] as List? ?? const []))
            PointsEntry.fromJson(e as Map<String, dynamic>),
        ],
      );
}

class PointsEntry {
  const PointsEntry({required this.points, required this.reason, this.referenceId});

  final int points;
  final String reason;
  final String? referenceId;

  factory PointsEntry.fromJson(Map<String, dynamic> json) => PointsEntry(
        points: (json['points'] as num?)?.toInt() ?? 0,
        reason: json['reason'] as String? ?? '',
        referenceId: json['reference_id'] as String?,
      );
}
