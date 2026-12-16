class Note {
  final String id;
  final String title;
  final String content;
  final DateTime createdAt;
  final DateTime updatedAt;

  /// All images attached to this note (app-storage file paths).
  final List<String> imagePaths;

  Note({
    required this.id,
    this.title = '',
    required this.content,
    required this.createdAt,
    DateTime? updatedAt,
    List<String>? imagePaths,
    String? imagePath,
  })  : updatedAt = updatedAt ?? createdAt,
        imagePaths = List.unmodifiable([
          ...?imagePaths,
          if (imagePath != null &&
              imagePath.isNotEmpty &&
              !(imagePaths?.contains(imagePath) ?? false))
            imagePath,
        ]);

  /// First image, for older callers / single-image display.
  String? get imagePath => imagePaths.isEmpty ? null : imagePaths.first;

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'createdAt': createdAt.toIso8601String(),
      'updatedAt': updatedAt.toIso8601String(),
      'imagePaths': imagePaths,
      // Kept for backward compatibility with older app versions.
      'imagePath': imagePath,
    };
  }

  factory Note.fromJson(Map<String, dynamic> json) {
    final createdAt = DateTime.parse(json['createdAt'] as String);
    final paths = <String>[];
    final rawList = json['imagePaths'];
    if (rawList is List) {
      for (final entry in rawList) {
        if (entry is String && entry.isNotEmpty && !paths.contains(entry)) {
          paths.add(entry);
        }
      }
    }
    // Older notes only have a single imagePath.
    final legacy = json['imagePath'];
    if (legacy is String && legacy.isNotEmpty && !paths.contains(legacy)) {
      paths.add(legacy);
    }
    return Note(
      id: json['id'] as String,
      // Older notes have no title/updatedAt; default safely.
      title: (json['title'] as String?) ?? '',
      content: (json['content'] as String?) ?? '',
      createdAt: createdAt,
      updatedAt: json['updatedAt'] != null
          ? DateTime.parse(json['updatedAt'] as String)
          : createdAt,
      imagePaths: paths,
    );
  }
}
