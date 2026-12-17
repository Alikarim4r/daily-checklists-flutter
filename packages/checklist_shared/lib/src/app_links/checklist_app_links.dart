import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/location_hierarchy.dart';

/// The three Daily Checklists apps, with the address each one answers to.
enum ChecklistApp {
  admin(
    scheme: 'checkadmin',
    webPath: 'admin',
    title: 'CheckAdmin',
    descriptionEn: 'Set up sites, checklists and users',
    descriptionAr: 'إعداد المواقع والقوائم والمستخدمين',
    icon: Icons.admin_panel_settings_outlined,
  ),
  entry(
    scheme: 'checkin',
    webPath: 'entry',
    title: 'CheckIn',
    descriptionEn: 'Fill in checklists on site',
    descriptionAr: 'تعبئة القوائم في الموقع',
    icon: Icons.edit_note_outlined,
  ),
  viewer(
    scheme: 'checkview',
    webPath: 'viewer',
    title: 'CheckView',
    descriptionEn: 'Review, approve and export reports',
    descriptionAr: 'مراجعة واعتماد وتصدير التقارير',
    icon: Icons.fact_check_outlined,
  );

  const ChecklistApp({
    required this.scheme,
    required this.webPath,
    required this.title,
    required this.descriptionEn,
    required this.descriptionAr,
    required this.icon,
  });

  final String scheme;
  final String webPath;

  /// Display name; [name] stays the enum's own identifier.
  final String title;
  final String descriptionEn;
  final String descriptionAr;
  final IconData icon;
}

/// What travels between the apps: the chosen filters and the date. Nothing
/// else is carried, and every id is checked again against the receiving
/// user's own authorized scope (`LocationFilterScope.normalize`).
@immutable
class ChecklistAppContext {
  const ChecklistAppContext({
    this.selection = const LocationFilterSelection(),
    this.date,
  });

  final LocationFilterSelection selection;
  final DateTime? date;

  static final _idPattern = RegExp(r'^[A-Za-z0-9_.:-]{1,100}$');
  static final _datePattern = RegExp(r'^(\d{4})-(\d{2})-(\d{2})$');

  bool get isEmpty =>
      date == null &&
      LocationFilterDimension.values.every(
        (d) => selection.valueFor(d) == null,
      );

  Map<String, String> toQuery() => {
    for (final d in LocationFilterDimension.values)
      if (selection.valueFor(d) != null) d.name: selection.valueFor(d)!,
    if (date != null)
      'date':
          '${date!.year.toString().padLeft(4, '0')}-'
          '${date!.month.toString().padLeft(2, '0')}-'
          '${date!.day.toString().padLeft(2, '0')}',
  };

  /// Reads a link; anything malformed is dropped rather than guessed.
  static ChecklistAppContext? fromQuery(Map<String, String> query) {
    var selection = const LocationFilterSelection();
    for (final d in LocationFilterDimension.values) {
      final value = query[d.name];
      if (value != null && _idPattern.hasMatch(value)) {
        selection = selection.withValue(d, value);
      }
    }
    DateTime? date;
    final match = _datePattern.firstMatch(query['date'] ?? '');
    if (match != null) {
      final y = int.parse(match.group(1)!);
      final m = int.parse(match.group(2)!);
      final d = int.parse(match.group(3)!);
      final parsed = DateTime(y, m, d);
      if (parsed.year == y && parsed.month == m && parsed.day == d) {
        date = parsed;
      }
    }
    final result = ChecklistAppContext(selection: selection, date: date);
    return result.isEmpty ? null : result;
  }
}

/// Opens one app from another and hands over the [ChecklistAppContext].
class ChecklistAppLinks {
  ChecklistAppLinks._();

  static const webOrigin = 'https://inspection.alielhassan.com';

  /// A link that reached this app and has not been applied yet.
  static final ValueNotifier<ChecklistAppContext?> incoming = ValueNotifier(
    null,
  );

  /// The filters and date the user is looking at now, for the apps button.
  static ChecklistAppContext current = const ChecklistAppContext();

  static StreamSubscription<Uri>? _subscription;

  /// Takes the pending link, so only one screen applies it.
  static ChecklistAppContext? take() {
    final value = incoming.value;
    incoming.value = null;
    return value;
  }

  static Uri appUri(ChecklistApp app, ChecklistAppContext context) {
    final query = context.toQuery();
    return Uri(
      scheme: app.scheme,
      host: 'open',
      queryParameters: query.isEmpty ? null : query,
    );
  }

  static Uri webUri(
    ChecklistApp app,
    ChecklistAppContext context, {
    Uri? base,
  }) {
    final origin = base ?? Uri.parse(webOrigin);
    final query = context.toQuery();
    return Uri(
      scheme: origin.scheme,
      host: origin.host,
      port: origin.hasPort ? origin.port : null,
      path: '/${app.webPath}/',
      queryParameters: query.isEmpty ? null : query,
    );
  }

  /// Starts listening for links addressed to [self]. Safe to call once at
  /// start-up; failures only mean the app opens without a preset filter.
  static Future<void> listen(ChecklistApp self) async {
    if (kIsWeb) {
      final ctx = ChecklistAppContext.fromQuery(Uri.base.queryParameters);
      if (ctx != null) incoming.value = ctx;
      return;
    }
    if (defaultTargetPlatform != TargetPlatform.android &&
        defaultTargetPlatform != TargetPlatform.iOS) {
      return;
    }
    try {
      _subscription ??= AppLinks().uriLinkStream.listen((uri) {
        if (uri.scheme != self.scheme) return;
        final ctx = ChecklistAppContext.fromQuery(uri.queryParameters);
        incoming.value = ctx ?? const ChecklistAppContext();
      }, onError: (Object _) {});
    } catch (_) {
      // Links are a convenience; the app works without them.
    }
  }

  /// Opens [app] with [context]. Falls back to the web version when the
  /// app is not installed. Returns false when nothing could be opened.
  static Future<bool> open(
    ChecklistApp app,
    ChecklistAppContext context,
  ) async {
    if (kIsWeb) {
      return _launch(
        webUri(app, context, base: Uri.base),
        LaunchMode.platformDefault,
        webOnlyWindowName: '_self',
      );
    }
    if (await _launch(
      appUri(app, context),
      LaunchMode.externalNonBrowserApplication,
    )) {
      return true;
    }
    return _launch(webUri(app, context), LaunchMode.externalApplication);
  }

  static Future<bool> _launch(
    Uri uri,
    LaunchMode mode, {
    String? webOnlyWindowName,
  }) async {
    try {
      return await launchUrl(
        uri,
        mode: mode,
        webOnlyWindowName: webOnlyWindowName,
      );
    } catch (_) {
      return false;
    }
  }
}

/// The apps button: opens one of the other two apps with the same filters
/// and date.
class ChecklistAppSwitcherButton extends StatelessWidget {
  const ChecklistAppSwitcherButton({
    super.key,
    required this.current,
    required this.language,
    this.linkContext,
  });

  final ChecklistApp current;
  final String language;

  /// The filters and date to hand over; defaults to [ChecklistAppLinks.current].
  final ChecklistAppContext Function()? linkContext;

  bool get _ar => language == 'ar';

  Future<void> _choose(BuildContext context) async {
    final picked = await showModalBottomSheet<ChecklistApp>(
      context: context,
      showDragHandle: true,
      builder: (sheet) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 4),
              child: Text(
                _ar ? 'فتح تطبيق آخر' : 'Open another app',
                style: Theme.of(sheet).textTheme.titleMedium,
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 0, 20, 8),
              child: Text(
                _ar
                    ? 'تنتقل معك الفلاتر والتاريخ المختاران.'
                    : 'Your chosen filters and date go with you.',
                style: Theme.of(sheet).textTheme.bodySmall,
              ),
            ),
            for (final app in ChecklistApp.values)
              if (app != current)
                ListTile(
                  key: ValueKey('app-switcher-${app.name}'),
                  leading: Icon(app.icon),
                  title: Text(app.title),
                  subtitle: Text(_ar ? app.descriptionAr : app.descriptionEn),
                  trailing: const Icon(Icons.open_in_new, size: 18),
                  onTap: () => Navigator.of(sheet).pop(app),
                ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
    if (picked == null) return;
    final ok = await ChecklistAppLinks.open(
      picked,
      (linkContext ?? () => ChecklistAppLinks.current)(),
    );
    if (!ok && context.mounted) {
      ScaffoldMessenger.maybeOf(context)?.showSnackBar(
        SnackBar(
          content: Text(
            _ar
                ? 'تعذر فتح ${picked.title}.'
                : 'Could not open ${picked.title}.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) => IconButton(
    key: const ValueKey('app-switcher'),
    tooltip: _ar ? 'التطبيقات الأخرى' : 'Other apps',
    icon: const Icon(Icons.apps_rounded),
    onPressed: () => _choose(context),
  );
}
