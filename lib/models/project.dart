import 'package:hive/hive.dart';

/// 一間舖頭 = 一個 Project。設備用 projectId 分組，互不撈埋。
class Project extends HiveObject {
  final String id;
  final String name;
  final DateTime? createdAt;
  final DateTime? lastUpdated;

  Project({
    required this.id,
    required this.name,
    this.createdAt,
    this.lastUpdated,
  });

  Project copyWith({String? name, DateTime? lastUpdated}) {
    return Project(
      id: id,
      name: name ?? this.name,
      createdAt: createdAt,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}
