import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/checkadmin_errors.dart';
import '../design/checkadmin_widgets.dart';
import 'audit_log_screen.dart';
import 'policies_screen.dart';
import 'report_logos_screen.dart';

class CompanyTab extends ConsumerStatefulWidget {
  const CompanyTab({super.key, required this.profile, required this.language});

  final Profile profile;
  final String language;

  @override
  ConsumerState<CompanyTab> createState() => _CompanyTabState();
}

class _CompanyTabState extends ConsumerState<CompanyTab> {
  Organization? _organization;
  SubscriptionEntitlement? _entitlement;
  Map<String, int> _usage = const {};
  bool _loading = true;
  bool _saving = false;
  String? _message;

  bool get ar => widget.language == 'ar';
  String _t(String en, String arText) => ar ? arText : en;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final organizationRepo = ref.read(organizationRepositoryProvider);
      final orgId = widget.profile.homeOrganizationId;

      Organization? organization;
      if (orgId != null) {
        organization = await organizationRepo.getById(orgId);
      } else if (widget.profile.isPlatformOwner) {
        // Transitional fallback for legacy platform-owner accounts that
        // predate the single-home-organization rule. No selector is exposed.
        final accessible = await organizationRepo.listOrganizations(
          activeOnly: true,
        );
        organization = accessible.firstOrNull;
      }

      final entitlement = await SubscriptionRepository().currentEntitlement();
      final usage = widget.profile.isPlatformOwner
          ? const <String, int>{}
          : await organizationRepo.companyUsageSummary();

      if (!mounted) return;
      setState(() {
        _organization = organization;
        _entitlement = entitlement;
        _usage = usage;
      });
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _editCompany() async {
    final org = _organization;
    if (org == null || widget.profile.isPlatformOwner) return;
    final nameEn = TextEditingController(text: org.nameEn);
    final nameAr = TextEditingController(text: org.nameAr);
    final country = TextEditingController(text: org.countryCode);
    var language = org.defaultLanguage;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          scrollable: true,
          title: Text(_t('Organization details', 'بيانات المنظمة')),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameEn,
                  decoration: InputDecoration(
                    labelText: _t(
                      'Organization name',
                      'اسم المنظمة بالإنجليزية',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameAr,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: _t(
                      'Organization name in Arabic',
                      'اسم المنظمة بالعربية',
                    ),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: country,
                  maxLength: 2,
                  textCapitalization: TextCapitalization.characters,
                  decoration: InputDecoration(
                    counterText: '',
                    labelText: _t('Country code', 'رمز الدولة'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: language,
                  decoration: InputDecoration(
                    labelText: _t('Default language', 'اللغة الافتراضية'),
                    border: const OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(value: 'en', child: Text('English')),
                    DropdownMenuItem(value: 'ar', child: Text('العربية')),
                    DropdownMenuItem(value: 'bn', child: Text('বাংলা')),
                    DropdownMenuItem(value: 'hi', child: Text('हिन्दी')),
                    DropdownMenuItem(value: 'ml', child: Text('മലയാളം')),
                    DropdownMenuItem(value: 'tl', child: Text('Filipino')),
                    DropdownMenuItem(value: 'ta', child: Text('தமிழ்')),
                  ],
                  onChanged: (value) {
                    if (value != null) setLocal(() => language = value);
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text(_t('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: Text(_t('Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) {
      nameEn.dispose();
      nameAr.dispose();
      country.dispose();
      return;
    }
    if (nameEn.text.trim().length < 2 ||
        !RegExp(r'^[A-Za-z]{2}$').hasMatch(country.text.trim().toUpperCase())) {
      nameEn.dispose();
      nameAr.dispose();
      country.dispose();
      setState(() {
        _message = _t(
          'Enter a valid organization name and 2-letter country code.',
          'أدخل اسم منظمة صحيحًا ورمز دولة من حرفين.',
        );
      });
      return;
    }
    setState(() => _saving = true);
    try {
      await ref
          .read(organizationRepositoryProvider)
          .updateMyOrganizationProfile(
            nameEn: nameEn.text,
            nameAr: nameAr.text,
            countryCode: country.text,
            defaultLanguage: language,
          );
      await _load();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    } finally {
      nameEn.dispose();
      nameAr.dispose();
      country.dispose();
      if (mounted) setState(() => _saving = false);
    }
  }

  void _openSubscription() {
    Navigator.of(context)
        .push(
          MaterialPageRoute<void>(
            builder: (_) => SubscriptionManagementScreen(
              profile: widget.profile,
              language: widget.language,
              onEntitlementChanged: (_) => _load(),
            ),
          ),
        )
        .then((_) => _load());
  }

  @override
  Widget build(BuildContext context) {
    final org = _organization;
    final entitlement = _entitlement;
    final plan = entitlement == null
        ? _t('No active plan', 'لا توجد خطة نشطة')
        : PlaySubscriptionCatalog.labelForTier(
            entitlement.planTier,
            widget.language,
          );
    final active = entitlement?.isActive == true;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 40),
        children: [
          CaContextBlock(
            loading: _loading,
            fields: [
              CaContextField(
                label: _t('Organization', 'المنظمة'),
                value: org?.nameFor(widget.language) ?? '—',
              ),
              CaContextField(
                label: _t('Subscription', 'الاشتراك'),
                value: plan,
              ),
              CaContextField(
                label: _t('Status', 'الحالة'),
                value: active
                    ? _t('Active', 'نشط')
                    : _t('Action required', 'يتطلب إجراء'),
              ),
            ],
          ),
          if (_message != null) ...[
            const SizedBox(height: 12),
            CaInlineNotice(message: _message!, tone: CaTone.warning),
          ],
          const SizedBox(height: 12),
          CaPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Icon(Icons.business_outlined),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _t('Organization details', 'بيانات المنظمة'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    if (!widget.profile.isPlatformOwner)
                      OutlinedButton.icon(
                        onPressed: _saving || org == null ? null : _editCompany,
                        icon: const Icon(Icons.edit_outlined, size: 17),
                        label: Text(_t('Edit', 'تعديل')),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                _InfoLine(
                  label: _t('English name', 'الاسم الإنجليزي'),
                  value: org?.nameEn ?? '—',
                ),
                _InfoLine(
                  label: _t('Arabic name', 'الاسم العربي'),
                  value: org?.nameAr ?? '—',
                ),
                _InfoLine(
                  label: _t('Country', 'الدولة'),
                  value: org?.countryCode ?? '—',
                ),
                _InfoLine(
                  label: _t('Default language', 'اللغة الافتراضية'),
                  value: org?.defaultLanguage.toUpperCase() ?? '—',
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          CaPanel(
            tone: active ? CaTone.good : CaTone.warning,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(
                      active
                          ? Icons.verified_outlined
                          : Icons.workspace_premium_outlined,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        _t('Subscription & billing', 'الاشتراك والفوترة'),
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                    ),
                    FilledButton.tonal(
                      onPressed: widget.profile.isPlatformOwner
                          ? null
                          : _openSubscription,
                      child: Text(_t('Manage', 'إدارة')),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(
                  active
                      ? _t(
                          'Google Play has verified the current subscription.',
                          'تم التحقق من الاشتراك الحالي عبر Google Play.',
                        )
                      : _t(
                          'Choose a plan and complete payment in Google Play to activate organization operations.',
                          'اختر خطة وأكمل الدفع عبر Google Play لتفعيل عمليات المنظمة.',
                        ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (!widget.profile.isPlatformOwner)
            CaPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _t('Usage', 'الاستخدام'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      _UsageChip(
                        label: _t('Users', 'المستخدمون'),
                        value: _usage['users'] ?? 0,
                      ),
                      _UsageChip(
                        label: _t('Sites', 'المواقع'),
                        value: _usage['sites'] ?? 0,
                      ),
                      _UsageChip(
                        label: _t('Buildings', 'المباني'),
                        value: _usage['buildings'] ?? 0,
                      ),
                      _UsageChip(
                        label: _t('Floors', 'الأدوار'),
                        value: _usage['floors'] ?? 0,
                      ),
                      _UsageChip(
                        label: _t('Areas', 'المساحات'),
                        value: _usage['areas'] ?? 0,
                      ),
                      _UsageChip(
                        label: _t('Checklists', 'القوائم'),
                        value: _usage['checklists'] ?? 0,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          const SizedBox(height: 12),
          if (org != null)
            CaPanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    _t('Organization controls', 'إعدادات المنظمة'),
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if ((org.joinCode ?? '').isNotEmpty)
                    CaCommandRow(
                      leading: const Icon(Icons.vpn_key_outlined),
                      title: _t(
                        'Organization join code',
                        'رمز الانضمام للمنظمة',
                      ),
                      subtitle: org.joinCode!,
                      trailing: const Icon(Icons.copy_rounded, size: 18),
                      showChevron: false,
                      onTap: () async {
                        await Clipboard.setData(
                          ClipboardData(text: org.joinCode!),
                        );
                        if (!context.mounted) return;
                        ScaffoldMessenger.of(context).showSnackBar(
                          SnackBar(
                            content: Text(
                              _t(
                                'Organization join code copied',
                                'تم نسخ رمز الانضمام للمنظمة',
                              ),
                            ),
                          ),
                        );
                      },
                    ),
                  CaCommandRow(
                    leading: const Icon(Icons.policy_outlined),
                    title: _t('Policies', 'السياسات'),
                    subtitle: _t(
                      'Evidence and inspection rules',
                      'قواعد الأدلة والفحص',
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => PoliciesScreen(
                          profile: widget.profile,
                          language: widget.language,
                          initialOrganizationId: org.id,
                        ),
                      ),
                    ),
                  ),
                  CaCommandRow(
                    leading: const Icon(Icons.image_outlined),
                    title: _t(
                      'Branding & report logos',
                      'الهوية وشعارات التقارير',
                    ),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => ReportLogosScreen.org(
                          organization: org,
                          language: widget.language,
                          canEdit: widget.profile.canManageStructure,
                        ),
                      ),
                    ),
                  ),
                  CaCommandRow(
                    leading: const Icon(Icons.manage_history_outlined),
                    title: _t('Audit log', 'سجل التدقيق'),
                    onTap: () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) =>
                            AuditLogScreen(language: widget.language),
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _InfoLine extends StatelessWidget {
  const _InfoLine({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 4),
    child: Row(
      children: [
        SizedBox(
          width: 150,
          child: Text(label, style: Theme.of(context).textTheme.bodySmall),
        ),
        Expanded(
          child: Text(
            value,
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
      ],
    ),
  );
}

class _UsageChip extends StatelessWidget {
  const _UsageChip({required this.label, required this.value});
  final String label;
  final int value;

  @override
  Widget build(BuildContext context) => Chip(
    avatar: CircleAvatar(child: Text('$value')),
    label: Text(label),
  );
}
