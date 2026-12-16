import 'package:checklist_viewer/design/checkview_motion.dart';
import 'package:checklist_viewer/design/checkview_sidebar.dart';
import 'package:checklist_viewer/design/checkview_tokens.dart';
import 'package:checklist_viewer/design/checkview_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('desktop sidebar switches destinations in Arabic RTL', (
    tester,
  ) async {
    int selected = -1;
    await tester.pumpWidget(
      MaterialApp(
        theme: CheckViewTheme.light,
        home: Directionality(
          textDirection: TextDirection.rtl,
          child: Scaffold(
            body: CvPremiumSidebar(
              expanded: true,
              selectedIndex: 0,
              onSelected: (index) => selected = index,
              items: const [
                CvSidebarItem(
                  Icons.fact_check_outlined,
                  Icons.fact_check,
                  'الفحوصات',
                ),
                CvSidebarItem(
                  Icons.insights_outlined,
                  Icons.insights,
                  'العمليات',
                ),
                CvSidebarItem(
                  Icons.handyman_outlined,
                  Icons.handyman,
                  'الإجراءات',
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('العمليات'));
    expect(selected, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('compact sidebar is tappable and does not overflow', (
    tester,
  ) async {
    int selected = -1;
    await tester.pumpWidget(
      MaterialApp(
        theme: CheckViewTheme.dark,
        home: Scaffold(
          body: CvPremiumSidebar(
            expanded: false,
            selectedIndex: 1,
            onSelected: (index) => selected = index,
            items: const [
              CvSidebarItem(
                Icons.fact_check_outlined,
                Icons.fact_check,
                'Inspections',
              ),
              CvSidebarItem(
                Icons.insights_outlined,
                Icons.insights,
                'Operations',
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byIcon(Icons.fact_check_outlined));
    expect(selected, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('page presence preserves child and blocks hidden actions', (
    tester,
  ) async {
    bool active = true;
    int taps = 0;
    Widget app() => MaterialApp(
      home: Scaffold(
        body: Stack(
          fit: StackFit.expand,
          children: [
            CvPagePresence(
              active: active,
              child: ElevatedButton(
                onPressed: () => taps++,
                child: const Text('Workspace action'),
              ),
            ),
          ],
        ),
      ),
    );
    await tester.pumpWidget(app());
    await tester.tap(find.text('Workspace action'));
    expect(taps, 1);
    active = false;
    await tester.pumpWidget(app());
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Workspace action'), findsOneWidget);
    final ignore = tester.widget<IgnorePointer>(
      find.byType(IgnorePointer).last,
    );
    expect(ignore.ignoring, true);
  });

  testWidgets('entrance motion settles and honors reduced motion', (
    tester,
  ) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(body: CvEntrance(child: Text('Loaded'))),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Loaded'), findsOneWidget);
    expect(tester.takeException(), isNull);

    Duration? observed;
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Builder(
            builder: (context) {
              observed = CvMotion.of(context, CvMotion.spatial);
              return const CvEntrance(child: Text('Accessible'));
            },
          ),
        ),
      ),
    );
    expect(observed, Duration.zero);
    expect(find.text('Accessible'), findsOneWidget);
  });
}
