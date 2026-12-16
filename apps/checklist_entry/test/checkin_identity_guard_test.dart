import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'supported platform chrome uses CheckIn without changing identifiers',
    () {
      final visibleFiles = <String>[
        'android/app/src/main/AndroidManifest.xml',
        'ios/Runner/Info.plist',
        'macos/Runner/Info.plist',
        'macos/Runner/Base.lproj/MainMenu.xib',
        'web/index.html',
        'web/manifest.json',
        'windows/runner/main.cpp',
        'windows/runner/Runner.rc',
        'linux/runner/my_application.cc',
      ];
      for (final path in visibleFiles) {
        expect(
          File(path).readAsStringSync(),
          contains('CheckIn'),
          reason: path,
        );
      }

      expect(
        File('android/app/build.gradle.kts').readAsStringSync(),
        contains('applicationId = "com.alielhassan.checkin"'),
      );
      expect(
        File('ios/Runner/Info.plist').readAsStringSync(),
        contains(r'$(PRODUCT_BUNDLE_IDENTIFIER)'),
      );
    },
  );

  test('CheckIn source exposes no prohibited contact channel', () {
    final source = Directory('lib')
        .listSync(recursive: true)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'))
        .map((file) => file.readAsStringSync())
        .join('\n')
        .toLowerCase();

    expect(source, isNot(contains('whatsapp')));
    expect(source, isNot(contains('telegram')));
    expect(source, isNot(contains('mailto:')));
    expect(source, isNot(contains('tel:')));
    for (final match in RegExp(
      r'[a-z0-9._%+-]+@[a-z0-9.-]+\.[a-z]{2,}',
    ).allMatches(source)) {
      expect(match.group(0), 'support@alielhassan.com');
    }
  });
  test('CheckIn keeps an encrypted offline identity and never time-logs out', () {
    final main = File('lib/main.dart').readAsStringSync();
    final authGate = File(
      '../../packages/checklist_shared/lib/src/widgets/auth_gate.dart',
    ).readAsStringSync();
    final queue = File(
      '../../packages/checklist_shared/lib/src/offline/offline_inspection_queue.dart',
    ).readAsStringSync();
    final authRepo = File(
      '../../packages/checklist_shared/lib/src/repositories/auth_repository.dart',
    ).readAsStringSync();

    expect(main, contains('allowOfflineAccess: true'));
    expect(authGate, isNot(contains('SessionRelockPolicy')));
    expect(authGate, contains('cachedOfflineProfile'));
    expect(
      authGate,
      contains('if (cached != null) return _offlineHome(cached);'),
    );
    expect(queue, contains('cacheOfflineProfile'));
    expect(queue, contains('cacheCatalog'));
    expect(queue, contains("'__offline_profile__'"));
    expect(authRepo, contains('purgeUserDataIfReady'));
  });
  test('signature autosave never clears a live drawing', () {
    final source = File(
      'lib/screens/entry_site_screen.dart',
    ).readAsStringSync();
    final start = source.indexOf('Future<void> _autoSaveNow()');
    final end = source.indexOf('void _setLanguage', start);
    final autosave = source.substring(start, end);
    expect(autosave, isNot(contains('_signature.clear()')));
    expect(
      source,
      contains('A live drawing always wins over an older saved preview/path'),
    );
  });

  test('cold start seeds auth from the persisted Supabase session', () {
    final providers = File(
      '../../packages/checklist_shared/lib/src/providers/providers.dart',
    ).readAsStringSync();
    final bootstrap = File(
      '../../packages/checklist_shared/lib/src/bootstrap/bootstrap.dart',
    ).readAsStringSync();
    expect(providers, contains('repository.currentSession'));
    expect(providers, contains('AuthChangeEvent.initialSession'));
    expect(bootstrap, contains('persistSession: true'));
    expect(bootstrap, contains('autoRefreshToken: true'));
  });

  test('autosaved signature never makes the editor read-only', () {
    final source = File(
      'lib/screens/entry_site_screen.dart',
    ).readAsStringSync();
    expect(source, contains('readOnly: locked'));
  });
}
