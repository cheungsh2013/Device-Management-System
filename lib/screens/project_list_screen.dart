import 'package:flutter/material.dart';

import '../models/project.dart';
import '../services/project_service.dart';
import 'device_list_screen.dart';
import 'scan_screen.dart';

/// Project（舖頭）列表：撳「設備管理」先入呢度，
/// 揀咗邊間舖頭先入嗰間嘅設備列表。
class ProjectListScreen extends StatefulWidget {
  /// true 時揀完 Project 直接去掃描（歡迎頁「掃描設備」入口）。
  final bool scanMode;

  const ProjectListScreen({super.key, this.scanMode = false});

  @override
  State<ProjectListScreen> createState() => _ProjectListScreenState();
}

class _ProjectListScreenState extends State<ProjectListScreen> {
  final _service = ProjectService();
  List<Project> _projects = [];
  Map<String, int> _counts = {};
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _isLoading = true);
    try {
      // 舊設備自動遷移入預設 Project，唔會唔見
      final projects = await _service.ensureMigrated();
      final counts = await _service.deviceCounts();
      if (!mounted) return;
      setState(() {
        _projects = projects;
        _counts = counts;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('載入 Project 失敗: $e')),
      );
    }
  }

  Future<String?> _askName({
    required String title,
    String initial = '',
    required String confirmLabel,
  }) async {
    final controller = TextEditingController(text: initial);
    final name = await showDialog<String>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Project 名稱（舖頭名）',
            hintText: '例如：尖沙咀分店',
          ),
          onSubmitted: (value) {
            if (value.trim().isNotEmpty) {
              Navigator.pop(dialogContext, value.trim());
            }
          },
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              final value = controller.text.trim();
              if (value.isEmpty) {
                ScaffoldMessenger.of(dialogContext).showSnackBar(
                  const SnackBar(content: Text('請輸入 Project 名稱')),
                );
                return;
              }
              Navigator.pop(dialogContext, value);
            },
            child: Text(confirmLabel),
          ),
        ],
      ),
    );
    controller.dispose();
    return name;
  }

  Future<void> _createProject() async {
    final name = await _askName(title: '新增 Project', confirmLabel: '新增');
    if (name == null) return;
    await _service.createProject(name);
    await _load();
  }

  Future<void> _renameProject(Project project) async {
    final name = await _askName(
      title: '改 Project 名',
      initial: project.name,
      confirmLabel: '確定',
    );
    if (name == null || name == project.name) return;
    await _service.renameProject(project.id, name);
    await _load();
  }

  Future<void> _deleteProject(Project project) async {
    final count = _counts[project.id] ?? 0;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('確認刪除 Project'),
        content: Text(
          '確定要刪除「${project.name}」嗎？\n'
          '入面 $count 部設備會一齊刪除，此操作不可恢復。',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('刪除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _service.deleteProject(project.id);
    await _load();
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Project「${project.name}」已刪除')),
    );
  }

  Future<void> _openProject(Project project) async {
    if (widget.scanMode) {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => ScanScreen(project: project)),
      );
    } else {
      await Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => DeviceListScreen(project: project)),
      );
    }
    if (mounted) await _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.scanMode ? '揀 Project 掃描' : 'Project 列表'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _projects.isEmpty
              ? Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.storefront_outlined,
                          size: 64, color: Colors.grey),
                      const SizedBox(height: 16),
                      const Text('未有 Project'),
                      const SizedBox(height: 8),
                      const Text(
                        '每間舖頭開一個 Project，設備分開記錄',
                        style: TextStyle(color: Colors.grey),
                      ),
                      const SizedBox(height: 20),
                      ElevatedButton.icon(
                        onPressed: _createProject,
                        icon: const Icon(Icons.add),
                        label: const Text('新增 Project'),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  itemCount: _projects.length,
                  itemBuilder: (context, index) {
                    final project = _projects[index];
                    final count = _counts[project.id] ?? 0;
                    return Card(
                      margin: const EdgeInsets.symmetric(
                          horizontal: 16, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: ListTile(
                        leading: const CircleAvatar(
                          child: Icon(Icons.storefront_outlined),
                        ),
                        title: Text(
                          project.name,
                          style: const TextStyle(
                              fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        subtitle: Text('$count 部設備'),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            PopupMenuButton<String>(
                              onSelected: (value) {
                                if (value == 'rename') {
                                  _renameProject(project);
                                } else if (value == 'delete') {
                                  _deleteProject(project);
                                }
                              },
                              itemBuilder: (context) => const [
                                PopupMenuItem(
                                  value: 'rename',
                                  child: ListTile(
                                    leading: Icon(Icons.edit_outlined),
                                    title: Text('改名'),
                                  ),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: ListTile(
                                    leading: Icon(Icons.delete_outline,
                                        color: Colors.red),
                                    title: Text('刪除 Project'),
                                  ),
                                ),
                              ],
                            ),
                            const Icon(Icons.chevron_right, color: Colors.grey),
                          ],
                        ),
                        onTap: () => _openProject(project),
                      ),
                    );
                  },
                ),
      floatingActionButton: _projects.isEmpty
          ? null
          : FloatingActionButton.extended(
              onPressed: _createProject,
              icon: const Icon(Icons.add),
              label: const Text('新增 Project'),
            ),
    );
  }
}
