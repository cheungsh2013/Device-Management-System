import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:device_management_new/adapters/hive_adapters.dart';
import 'package:device_management_new/models/device.dart';
import 'package:device_management_new/models/device_status.dart';
import 'package:device_management_new/models/device_type.dart';
import 'package:device_management_new/models/form_field_config.dart';
import 'package:device_management_new/models/project.dart';
import 'package:device_management_new/services/device_export.dart';
import 'package:device_management_new/services/project_service.dart';

Device makeDevice(String id, {String? projectId, String sn = ''}) => Device(
      id: id,
      name: '設備$id',
      deviceModel: 'M1',
      serialNumber: sn,
      type: DeviceType.other,
      status: DeviceStatus.active,
      projectId: projectId,
    );

void main() {
  group('project scoping', () {
    test('scopeDevices only returns that project devices', () {
      final devices = [
        makeDevice('1', projectId: 'shop-a'),
        makeDevice('2', projectId: 'shop-b'),
        makeDevice('3'),
      ];
      expect(
        ProjectService.scopeDevices(devices, 'shop-a').map((d) => d.id),
        ['1'],
      );
      expect(
        ProjectService.scopeDevices(devices, 'shop-b').map((d) => d.id),
        ['2'],
      );
    });

    test('export filename sanitised, extension stripped', () {
      expect(sanitizeExportFileName('尖沙咀分店'), '尖沙咀分店');
      expect(sanitizeExportFileName('尖沙咀分店.xlsx'), '尖沙咀分店');
      expect(sanitizeExportFileName('a/b:c*d'), 'a_b_c_d');
      expect(
          sanitizeExportFileName('  ', fallback: '預設 Project'), '預設 Project');
    });

    test('import row carries projectId; no name field still imports', () {
      final config = FormConfiguration(fields: [
        FormFieldConfig(id: 'serialNumber', name: 'SN碼', order: 0),
        FormFieldConfig(id: 'custom_note', name: '備註', order: 1),
      ]);
      final imported = deviceFromImportRow(
        {'SN碼': 'ABC123', '備註': '八達通機'},
        config: config,
        id: '9',
        projectId: 'shop-a',
      )!;
      expect(imported.projectId, 'shop-a');
      expect(imported.serialNumber, 'ABC123');
      expect(imported.dynamicFields?['custom_note'], '八達通機');
    });
  });

  group('hive migration', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('project_test');
      Hive.init(tempDir.path);
      await registerAdapters();
    });

    tearDown(() async {
      await Hive.close();
      if (await tempDir.exists()) await tempDir.delete(recursive: true);
    });

    test('existing devices migrate into default project, no loss', () async {
      final devices = await Hive.openBox<Device>('devices');
      await devices.putAll({
        '1': makeDevice('1', sn: 'SN1'),
        '2': makeDevice('2', sn: 'SN2'),
      });

      final service = ProjectService();
      final projects = await service.ensureMigrated();
      expect(projects, hasLength(1));
      expect(projects.single.name, '預設 Project');

      final scoped = await service.devicesForProject(projects.single.id);
      expect(scoped.map((d) => d.id).toSet(), {'1', '2'});

      // 再行一次唔會重覆建立
      final again = await service.ensureMigrated();
      expect(again, hasLength(1));
    });

    test('create/rename/delete project deletes only its devices', () async {
      final service = ProjectService();
      final shopA = await service.createProject('舖頭A');
      final shopB = await service.createProject('舖頭B');
      final devices = await Hive.openBox<Device>('devices');
      await devices.putAll({
        '1': makeDevice('1', projectId: shopA.id),
        '2': makeDevice('2', projectId: shopB.id),
      });

      await service.renameProject(shopA.id, '舖頭A改名');
      final renamed =
          (await service.listProjects()).firstWhere((p) => p.id == shopA.id);
      expect(renamed.name, '舖頭A改名');

      await service.deleteProject(shopA.id);
      expect(await service.devicesForProject(shopA.id), isEmpty);
      expect(
        (await service.devicesForProject(shopB.id)).map((d) => d.id),
        ['2'],
      );
      final projectsBox = await Hive.openBox<Project>('projects');
      expect(projectsBox.get(shopA.id), isNull);
    });
  });
}
