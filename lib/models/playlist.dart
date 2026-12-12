class UserPlaylist {
  const UserPlaylist({
    required this.id,
    required this.name,
    required this.trackPaths,
    required this.createdAtMs,
  });

  final String id;
  final String name;
  final List<String> trackPaths;
  final int createdAtMs;

  UserPlaylist copyWith({
    String? name,
    List<String>? trackPaths,
  }) {
    return UserPlaylist(
      id: id,
      name: name ?? this.name,
      trackPaths: trackPaths ?? this.trackPaths,
      createdAtMs: createdAtMs,
    );
  }

  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'trackPaths': trackPaths,
    'createdAtMs': createdAtMs,
  };

  factory UserPlaylist.fromJson(Map<String, dynamic> json) {
    final rawPaths = json['trackPaths'];
    return UserPlaylist(
      id: json['id'] as String? ?? '',
      name: json['name'] as String? ?? '未命名列表',
      trackPaths: rawPaths is List
          ? rawPaths.whereType<String>().toList()
          : const [],
      createdAtMs: json['createdAtMs'] as int? ?? 0,
    );
  }
}
