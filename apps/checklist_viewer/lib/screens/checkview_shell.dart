import 'dart:ui' show ImageFilter;

import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';

import '../design/checkview_tokens.dart';
import '../design/checkview_motion.dart';
import '../design/checkview_sidebar.dart';
import 'checkview_settings_drawer.dart';
import 'corrective_actions_screen.dart';
import 'ops_dashboard_screen.dart';
import 'viewer_home.dart';

/// Top-level CheckView navigation: inspections, operations, corrective
/// actions. A bottom bar on phones, a rail on wider screens.
class CheckViewShell extends StatefulWidget {
  const CheckViewShell({
    super.key,
    required this.profile,
    required this.language,
    required this.onLanguageChanged,
  });

  final Profile profile;
  final String language;
  final ValueChanged<String> onLanguageChanged;

  @override
  State<CheckViewShell> createState() => _CheckViewShellState();
}

class _CheckViewShellState extends State<CheckViewShell> {
  static const _inspections = 0;
  static const _operations = 1;
  static const _actions = 2;

  final _scaffoldKey = GlobalKey<ScaffoldState>();
  final _homeKey = GlobalKey<ViewerHomeState>();
  int _index = _inspections;

  /// Destinations are built on first visit so Operations does not load its
  /// metrics at sign-in.
  final Set<int> _visited = {_inspections};

  bool get ar => widget.language == 'ar';

  void _select(int index) {
    if (index == _index) return;
    final returningHome = index == _inspections;
    setState(() {
      _index = index;
      _visited.add(index);
    });
    // Reviews and actions elsewhere may have changed today's records.
    if (returningHome) _homeKey.currentState?.reload();
  }

  void _openSettings() => _scaffoldKey.currentState?.openEndDrawer();

  Future<void> _openInspectionFromOperations(String id) async {
    _select(_inspections);
    await _homeKey.currentState?.openInspectionById(id);
  }

  List<(IconData, IconData, String)> get _destinations => [
    (
      Icons.fact_check_outlined,
      Icons.fact_check,
      ar ? 'الفحوصات' : 'Inspections',
    ),
    (Icons.insights_outlined, Icons.insights, ar ? 'العمليات' : 'Operations'),
    (Icons.handyman_outlined, Icons.handyman, ar ? 'الإجراءات' : 'Actions'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = CheckViewColors.of(context);
    final useRail = MediaQuery.sizeOf(context).width >= CvBreakpoint.rail;
    final pages = Stack(
      fit: StackFit.expand,
      children: [
        CvPagePresence(
          active: _index == _inspections,
          child: ViewerHome(
            key: _homeKey,
            profile: widget.profile,
            language: widget.language,
            active: _index == _inspections,
            onOpenSettings: _openSettings,
          ),
        ),
        if (_visited.contains(_operations))
          CvPagePresence(
            active: _index == _operations,
            child: OpsDashboardScreen(
              profile: widget.profile,
              language: widget.language,
              onOpenInspection: _openInspectionFromOperations,
              onOpenSettings: _openSettings,
            ),
          ),
        if (_visited.contains(_actions))
          CvPagePresence(
            active: _index == _actions,
            child: CorrectiveActionsScreen(
              profile: widget.profile,
              language: widget.language,
              onOpenSettings: _openSettings,
            ),
          ),
      ],
    );

    return PopScope(
      canPop: _index == _inspections,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _index != _inspections) _select(_inspections);
      },
      child: Scaffold(
        key: _scaffoldKey,
        endDrawer: CheckViewSettingsDrawer(
          profile: widget.profile,
          language: widget.language,
          onLanguageChanged: widget.onLanguageChanged,
        ),
        body: useRail
            ? Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  CvPremiumSidebar(
                    expanded: MediaQuery.sizeOf(context).width >= 1120,
                    selectedIndex: _index,
                    onSelected: _select,
                    items: [
                      for (final (icon, selectedIcon, label) in _destinations)
                        CvSidebarItem(icon, selectedIcon, label),
                    ],
                  ),
                  VerticalDivider(width: 1, color: c.hairline),
                  Expanded(child: pages),
                ],
              )
            : pages,
        bottomNavigationBar: useRail
            ? null
            : ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: 18, sigmaY: 18),
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: c.surface.withValues(alpha: 0.94),
                      border: Border(top: BorderSide(color: c.hairline)),
                      boxShadow: [
                        BoxShadow(
                          color: c.ink.withValues(alpha: 0.09),
                          blurRadius: 24,
                          offset: const Offset(0, -6),
                        ),
                      ],
                    ),
                    child: SafeArea(
                      top: false,
                      child: NavigationBar(
                        selectedIndex: _index,
                        onDestinationSelected: _select,
                        destinations: [
                          for (final (icon, selectedIcon, label)
                              in _destinations)
                            NavigationDestination(
                              icon: Icon(icon),
                              selectedIcon: Icon(selectedIcon),
                              label: label,
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
      ),
    );
  }
}
