enum SyncStatus { pending, synced, failed }

class Visit {
  const Visit({
    required this.id,
    required this.shopName,
    required this.outcome,
    required this.note,
    required this.createdAt,
    required this.status,
    required this.syncAttempts,
    this.imagePath,
  });

  final String id;
  final String shopName;
  final String outcome;
  final String note;
  final DateTime createdAt;
  final SyncStatus status;
  final int syncAttempts;
  final String? imagePath;

  Visit copyWith({
    SyncStatus? status,
    int? syncAttempts,
  }) =>
      Visit(
        id: id,
        shopName: shopName,
        outcome: outcome,
        note: note,
        createdAt: createdAt,
        status: status ?? this.status,
        syncAttempts: syncAttempts ?? this.syncAttempts,
        imagePath: imagePath,
      );

  Map<String, Object?> toJson() => {
        'id': id,
        'shopName': shopName,
        'outcome': outcome,
        'note': note,
        'createdAt': createdAt.toIso8601String(),
        'status': status.name,
        'syncAttempts': syncAttempts,
        'imagePath': imagePath,
      };

  factory Visit.fromJson(Map<String, dynamic> json) {
    // Read records from the previous app format as well.
    final oldSynced = json['synced'] as bool? ?? false;
    final statusName = json['status'] as String?;
    return Visit(
      id: json['id'] as String,
      shopName: (json['shopName'] ?? json['shop']) as String,
      outcome: json['outcome'] as String,
      note: json['note'] as String? ?? '',
      createdAt: DateTime.parse(json['createdAt'] as String),
      status: statusName == null
          ? (oldSynced ? SyncStatus.synced : SyncStatus.pending)
          : SyncStatus.values.firstWhere(
              (status) => status.name == statusName,
              orElse: () => SyncStatus.pending,
            ),
      syncAttempts: json['syncAttempts'] as int? ?? 0,
      imagePath: json['imagePath'] as String?,
    );
  }
}
