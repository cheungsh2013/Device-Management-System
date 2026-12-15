import 'package:hive/hive.dart';
import 'package:uuid/uuid.dart';

import '../models/device.dart';
import '../models/project.dart';

/// Project（舖頭）管理：建立、改名、刪除、舊設備遷移。
///
/// 舊版本設備冇 projectId；第一次開 Project 列表時會自動建立
/// 「預設 Project」並將所有未分組設備放入去，唔會唔見資料。
class ProjectService {
  static const String defaultProjectId = 'default-project';
  static const String defaultProjectName = '預設 Project';

  Future<Box<Project>> _projectBox() => Hive.openBox<Project>('projects');
  Future<Box<Device>> _deviceBox() => Hive.openBox<Device>('devices');

  /// 只屬於某個 Project 嘅設備（純函數，方便測試）。
  static List<Device> scopeDevices(List<Device> devices, String projectId) =>
      devices.where((d) => d.projectId == projectId).toList();

  /// 確保舊設備有 Project 歸屬。回傳全部 Project（按建立時間、名稱排序）。
  Future<List<Project>> ensureMigrated() async {
    final projects = await _projectBox();
    final devices = await _deviceBox();
    final knownIds = projects.keys.map((k) => k.toString()).toSet();

    final orphans = devices.values
        .where((d) =>
            d.projectId == null ||
            d.projectId!.isEmpty ||
            !knownIds.contains(d.projectId))
        .toList();

    if (orphans.isNotEmpty) {
      var target = projects.get(defaultProjectId);
      target ??= projects.values.isNotEmpty ? projects.values.first : null;
      if (target == null) {
        final now = DateTime.now();
        target = Project(
          id: defaultProjectId,
          name: defaultProjectName,
          createdAt: now,
          lastUpdated: now,
        );
        await projects.put(target.id, target);
      }
      await devices.putAll({
        for (final d in orphans) d.id: d.copyWith(projectId: target.id),
      });
    }
    return listProjects();
  }

  Future<List<Project>> listProjects() async {
    final box = await _projectBox();
    final list = box.values.toList()
      ..sort((a, b) {
        final byDate = (a.createdAt ?? DateTime(2000))
            .compareTo(b.createdAt ?? DateTime(2000));
        return byDate != 0 ? byDate : a.name.compareTo(b.name);
      });
    return list;
  }

  Future<Map<String, int>> deviceCounts() async {
    final devices = await _deviceBox();
    final counts = <String, int>{};
    for (final d in devices.values) {
      final id = d.projectId;
      if (id != null) counts[id] = (counts[id] ?? 0) + 1;
    }
    return counts;
  }

  Future<Project> createProject(String name) async {
    final now = DateTime.now();
    final project = Project(
      id: const Uuid().v4(),
      name: name.trim(),
      createdAt: now,
      lastUpdated: now,
    );
    final box = await _projectBox();
    await box.put(project.id, project);
    return project;
  }

  Future<void> renameProject(String id, String name) async {
    final box = await _projectBox();
    final existing = box.get(id);
    if (existing == null) return;
    await box.put(
      id,
      existing.copyWith(name: name.trim(), lastUpdated: DateTime.now()),
    );
  }

  /// 刪除 Project 連同入面全部設備（UI 要先警告用戶）。
  Future<void> deleteProject(String id) async {
    final devices = await _deviceBox();
    final keys = devices.values
        .where((d) => d.projectId == id)
        .map((d) => d.id)
        .toList();
    await devices.deleteAll(keys);
    final projects = await _projectBox();
    await projects.delete(id);
  }

  Future<List<Device>> devicesForProject(String projectId) async {
    await ensureMigrated();
    final devices = await _deviceBox();
    return scopeDevices(devices.values.toList(), projectId);
  }
}
