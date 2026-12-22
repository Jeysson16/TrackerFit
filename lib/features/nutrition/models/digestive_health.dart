enum DigestiveHealthStatus { unspecified, none, reported }

class DigestiveHealth {
  final DigestiveHealthStatus status;
  final String condition;
  final String dietaryNotes;

  const DigestiveHealth({
    this.status = DigestiveHealthStatus.unspecified,
    this.condition = '',
    this.dietaryNotes = '',
  });

  bool get isValid =>
      status != DigestiveHealthStatus.reported || condition.trim().isNotEmpty;

  factory DigestiveHealth.fromJson(Map<String, dynamic> json) {
    final status = DigestiveHealthStatus.values.firstWhere(
      (value) => value.name == json['status'],
      orElse: () => DigestiveHealthStatus.unspecified,
    );
    return DigestiveHealth(
      status: status,
      condition: status == DigestiveHealthStatus.reported
          ? (json['condition'] as String? ?? '').trim()
          : '',
      dietaryNotes: status == DigestiveHealthStatus.reported
          ? (json['dietary_notes'] as String? ?? '').trim()
          : '',
    );
  }

  Map<String, dynamic> toJson() => {
    'status': status.name,
    'condition': status == DigestiveHealthStatus.reported
        ? condition.trim()
        : '',
    'dietary_notes': status == DigestiveHealthStatus.reported
        ? dietaryNotes.trim()
        : '',
  };
}
