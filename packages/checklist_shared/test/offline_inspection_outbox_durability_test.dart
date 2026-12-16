import 'dart:convert';
import 'dart:io';

import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hive_flutter/hive_flutter.dart';

/// CheckIn keeps an inspection and its photos in the encrypted outbox while
/// the network is down. These tests check that nothing is lost when a sync
/// attempt fails or the app is closed and opened again before it syncs.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  FlutterSecureStorage.setMockInitialValues({});

  late Directory temp;
  setUpAll(() async {
    temp = Directory.systemTemp.createTempSync('checkin-outbox-');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          (call) async => temp.path,
        );
    await OfflineInspectionQueue.init();
  });
  tearDownAll(() async {
    await OfflineInspectionQueue.instance.purgeUserData();
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(
          const MethodChannel('plugins.flutter.io/path_provider'),
          null,
        );
    if (temp.existsSync()) temp.deleteSync(recursive: true);
  });

  final photo = List<int>.generate(4096, (i) => (i * 31) % 256);

  Map<String, dynamic> payload() => {
    'action': 'submit',
    'inspectionId': 'inspection-1',
    'inspectorName': 'Inspector',
    'items': [
      {'item_index': 3, 'response': 'fail', 'issue_image_path': 'offline://p1'},
    ],
    'media': [
      {
        'placeholder': 'offline://p1',
        'bytesBase64': base64Encode(photo),
        'fileName': 'issue.jpg',
        'contentType': 'image/jpeg',
        'kind': 'issue',
        'itemIndex': 3,
      },
    ],
  };

  test('a failed sync keeps the inspection and its photo bytes', () async {
    final queue = OfflineInspectionQueue.instance;
    await queue.purgeUserData();
    await queue.enqueue(localId: 'local-1', payload: payload());
    await queue.markAttempt('local-1');
    await queue.markFailure('local-1', 'SocketException: no network');

    expect(queue.pendingCount, 1);
    expect(queue.failedCount, 1);
    expect(queue.pendingImageCount, 1);
    final stored = queue.pending().single.value;
    final media = (stored['media'] as List).single as Map;
    expect(base64Decode(media['bytesBase64'] as String), photo);
    expect((stored['_queue'] as Map)['attempts'], 1);
  });

  test('the outbox survives closing and reopening the app', () async {
    final queue = OfflineInspectionQueue.instance;
    await queue.purgeUserData();
    await queue.enqueue(localId: 'local-2', payload: payload());
    final before = queue.pending().single.value['_queue'] as Map;

    await Hive.close();
    expect(queue.isReady, isFalse);
    await OfflineInspectionQueue.init();
    expect(queue.isReady, isTrue);

    final entry = queue.pending().single;
    expect(entry.key, 'local-2');
    final media = (entry.value['media'] as List).single as Map;
    expect(base64Decode(media['bytesBase64'] as String), photo);
    expect((entry.value['_queue'] as Map)['createdAt'], before['createdAt']);
  });

  test('saving again offline keeps the original queue order', () async {
    final queue = OfflineInspectionQueue.instance;
    await queue.purgeUserData();
    await queue.enqueue(localId: 'first', payload: payload());
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await queue.enqueue(localId: 'second', payload: payload());
    await queue.markAttempt('first');
    await queue.markFailure('first', 'timeout');
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await queue.enqueue(localId: 'first', payload: payload());

    expect(queue.pending().map((e) => e.key), ['first', 'second']);
    final meta = queue.pending().first.value['_queue'] as Map;
    expect(meta['status'], 'pending');
    expect(meta['attempts'], 1);
  });

  test('an entry leaves the outbox only when it is removed', () async {
    final queue = OfflineInspectionQueue.instance;
    await queue.purgeUserData();
    await queue.enqueue(localId: 'local-3', payload: payload());
    await queue.markDeferred('local-3');
    expect(queue.pendingCount, 1);
    await queue.remove('local-3');
    expect(queue.pendingCount, 0);
  });
}
