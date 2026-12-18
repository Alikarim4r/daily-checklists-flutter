import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('filters and date survive the trip between apps', () {
    final sent = ChecklistAppContext(
      selection: const LocationFilterSelection(
        organizationId: 'org-1',
        siteId: '6f1c2a5e-0b1d-4c55-9a51-1d2e3f4a5b6c',
        buildingId: 'b-12',
        departmentId: 'dep.cleaning',
      ),
      date: DateTime(2026, 12, 17),
    );
    final uri = ChecklistAppLinks.appUri(ChecklistApp.viewer, sent);
    expect(uri.scheme, 'checkview');
    expect(uri.host, 'open');
    final received = ChecklistAppContext.fromQuery(uri.queryParameters)!;
    expect(received.selection.organizationId, 'org-1');
    expect(received.selection.siteId, sent.selection.siteId);
    expect(received.selection.buildingId, 'b-12');
    expect(received.selection.departmentId, 'dep.cleaning');
    expect(received.date, DateTime(2026, 12, 17));
  });

  test('web fallback keeps the app path and the filters', () {
    final uri = ChecklistAppLinks.webUri(
      ChecklistApp.entry,
      ChecklistAppContext(
        selection: const LocationFilterSelection(siteId: 's1'),
        date: DateTime(2026, 1, 5),
      ),
    );
    expect(uri.toString(), startsWith(ChecklistAppLinks.webOrigin));
    expect(uri.path, '/entry/');
    expect(uri.queryParameters, {'site': 's1', 'date': '2026-01-05'});
  });

  test('malformed values are dropped, not guessed', () {
    final ctx = ChecklistAppContext.fromQuery({
      'site': "x' or 1=1",
      'building': 'b-1',
      'date': '2026-02-31',
      'code': 'abc',
    })!;
    expect(ctx.selection.siteId, isNull);
    expect(ctx.selection.buildingId, 'b-1');
    expect(ctx.date, isNull);
    expect(ChecklistAppContext.fromQuery({'date': 'yesterday'}), isNull);
  });

  test('a pending link is applied once', () {
    ChecklistAppLinks.incoming.value = const ChecklistAppContext(
      selection: LocationFilterSelection(siteId: 's1'),
    );
    expect(ChecklistAppLinks.take()?.selection.siteId, 's1');
    expect(ChecklistAppLinks.take(), isNull);
  });

  testWidgets('apps button offers the two other apps', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          appBar: AppBar(
            actions: const [
              ChecklistAppSwitcherButton(
                current: ChecklistApp.entry,
                language: 'ar',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const ValueKey('app-switcher')));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-switcher-admin')), findsOneWidget);
    expect(find.byKey(const ValueKey('app-switcher-viewer')), findsOneWidget);
    expect(find.byKey(const ValueKey('app-switcher-entry')), findsNothing);
    expect(find.text('تنتقل معك الفلاتر والتاريخ المختاران.'), findsOneWidget);
  });
}
