import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/checkadmin_errors.dart';

class FirstCompanySetupScreen extends ConsumerStatefulWidget {
  const FirstCompanySetupScreen({
    super.key,
    required this.profile,
    required this.language,
    required this.onCompleted,
  });

  final Profile profile;
  final String language;
  final VoidCallback onCompleted;

  @override
  ConsumerState<FirstCompanySetupScreen> createState() =>
      _FirstCompanySetupScreenState();
}

class _FirstCompanySetupScreenState
    extends ConsumerState<FirstCompanySetupScreen> {
  final _formKey = GlobalKey<FormState>();
  final _siteEn = TextEditingController();
  final _siteAr = TextEditingController();
  final _buildingCode = TextEditingController(text: 'B1');
  final _buildingEn = TextEditingController(text: 'Building 1');
  final _buildingAr = TextEditingController();
  final _floorCode = TextEditingController(text: 'GF');
  final _floorEn = TextEditingController(text: 'Ground Floor');
  final _floorAr = TextEditingController();
  final _floorLevel = TextEditingController(text: '0');
  final _areaCode = TextEditingController(text: 'A1');
  final _areaEn = TextEditingController(text: 'Main Area');
  final _areaAr = TextEditingController();
  final _customChecklistEn = TextEditingController();
  final _customChecklistAr = TextEditingController();

  String _areaType = 'other';
  String _checklistSource = 'included';
  String? _selectedMyTemplateId;
  String? _selectedLibraryTemplateId;

  List<ChecklistTemplate> _myTemplates = const [];
  List<ChecklistLibraryTemplate> _libraryTemplates = const [];
  bool _checklistsLoading = true;
  bool _busy = false;
  String? _message;

  bool get ar => widget.language == 'ar';
  String _t(String en, String arText) => ar ? arText : en;

  @override
  void initState() {
    super.initState();
    _loadChecklistOptions();
  }

  @override
  void dispose() {
    for (final controller in [
      _siteEn,
      _siteAr,
      _buildingCode,
      _buildingEn,
      _buildingAr,
      _floorCode,
      _floorEn,
      _floorAr,
      _floorLevel,
      _areaCode,
      _areaEn,
      _areaAr,
      _customChecklistEn,
      _customChecklistAr,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _loadChecklistOptions() async {
    final organizationId = widget.profile.homeOrganizationId;
    if (organizationId == null) {
      if (mounted) {
        setState(() {
          _checklistsLoading = false;
          _message = _t(
            'Your account is not linked to a company.',
            'حسابك غير مرتبط بشركة.',
          );
        });
      }
      return;
    }

    try {
      final allTemplates = await ref
          .read(catalogRepositoryProvider)
          .listTemplates();
      final library = await ref
          .read(checklistLibraryRepositoryProvider)
          .listTemplates(organizationId: organizationId);

      final my = [
        for (final template in allTemplates)
          if (template.organizationId == organizationId && template.isActive)
            template,
      ];

      if (!mounted) return;
      setState(() {
        _myTemplates = my;
        _libraryTemplates = library;
        _checklistsLoading = false;

        if (_myTemplates.isNotEmpty) {
          _checklistSource = 'my';
          _selectedMyTemplateId = _myTemplates.first.id;
        } else {
          ChecklistLibraryTemplate? firstIncluded;
          for (final template in _libraryTemplates) {
            if (!template.isPremium && template.canAccess) {
              firstIncluded = template;
              break;
            }
          }
          if (firstIncluded != null) {
            _checklistSource = 'included';
            _selectedLibraryTemplateId = firstIncluded.id;
          } else {
            _checklistSource = 'custom';
          }
        }
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _checklistsLoading = false;
        _checklistSource = 'custom';
        _message = checkAdminUserMessage(error, widget.language);
      });
    }
  }

  String? _required(String? value) =>
      (value?.trim().isEmpty ?? true) ? _t('Required', 'مطلوب') : null;

  Widget _field(
    TextEditingController controller,
    String label, {
    bool required = true,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
        isDense: true,
      ),
      validator: required ? _required : null,
    );
  }

  Widget _section(
    BuildContext context, {
    required int number,
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 16,
                  child: Text(
                    '$number',
                    style: const TextStyle(fontWeight: FontWeight.w800),
                  ),
                ),
                const SizedBox(width: 10),
                Icon(icon, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 14),
            ...children,
          ],
        ),
      ),
    );
  }

  List<ChecklistLibraryTemplate> get _includedTemplates => [
    for (final template in _libraryTemplates)
      if (!template.isPremium) template,
  ];

  List<ChecklistLibraryTemplate> get _premiumTemplates => [
    for (final template in _libraryTemplates)
      if (template.isPremium) template,
  ];

  ChecklistTemplate? get _selectedMyTemplate {
    for (final template in _myTemplates) {
      if (template.id == _selectedMyTemplateId) return template;
    }
    return null;
  }

  ChecklistLibraryTemplate? get _selectedLibraryTemplate {
    for (final template in _libraryTemplates) {
      if (template.id == _selectedLibraryTemplateId) return template;
    }
    return null;
  }

  String _serviceTypeForArea() => switch (_areaType) {
    'washroom' => 'hygiene',
    'kitchen' => 'hygiene',
    'plant_room' => 'maintenance',
    'office' => 'soft_services',
    'pantry' => 'soft_services',
    'prayer_hall' => 'soft_services',
    _ => 'other',
  };

  Widget _sourceChip(String value, String label, IconData icon) {
    final selected = _checklistSource == value;
    return ChoiceChip(
      selected: selected,
      avatar: Icon(icon, size: 17),
      label: Text(label),
      onSelected: (_) {
        setState(() {
          _checklistSource = value;
          if (value == 'my' &&
              _selectedMyTemplateId == null &&
              _myTemplates.isNotEmpty) {
            _selectedMyTemplateId = _myTemplates.first.id;
          }
          if (value == 'included' || value == 'premium') {
            final rows = value == 'included'
                ? _includedTemplates
                : _premiumTemplates;
            final currentBelongsToGroup = rows.any(
              (template) => template.id == _selectedLibraryTemplateId,
            );
            if (!currentBelongsToGroup) {
              _selectedLibraryTemplateId = rows.isEmpty ? null : rows.first.id;
            }
          }
        });
      },
    );
  }

  Widget _templateList() {
    if (_checklistsLoading) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 18),
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_checklistSource == 'custom') {
      return Column(
        children: [
          _field(_customChecklistEn, _t('Checklist name', 'اسم قائمة الفحص')),
          const SizedBox(height: 10),
          _field(
            _customChecklistAr,
            _t(
              'Arabic checklist name (optional)',
              'اسم القائمة بالعربية (اختياري)',
            ),
            required: false,
          ),
          const SizedBox(height: 8),
          Text(
            _t(
              'An empty company checklist will be created. You can add its items immediately after setup from Checklists.',
              'سيتم إنشاء قائمة خاصة بالشركة بدون بنود، ويمكنك إضافة البنود مباشرة بعد الإعداد من تبويب القوائم.',
            ),
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ],
      );
    }

    if (_checklistSource == 'my') {
      if (_myTemplates.isEmpty) {
        return _emptyChecklistGroup(
          _t(
            'You do not have company checklists yet. Choose Included or create a Custom checklist.',
            'لا توجد لديك قوائم خاصة بالشركة بعد. اختر Included أو أنشئ قائمة Custom.',
          ),
        );
      }
      return Column(
        children: [
          for (final template in _myTemplates)
            _checklistTile(
              title: template.nameFor(widget.language),
              subtitle: '${template.familyCode} · v${template.versionNumber}',
              selected: _selectedMyTemplateId == template.id,
              enabled: true,
              badge: _t('My', 'قائمتي'),
              onTap: () => setState(() => _selectedMyTemplateId = template.id),
            ),
        ],
      );
    }

    final rows = _checklistSource == 'included'
        ? _includedTemplates
        : _premiumTemplates;
    if (rows.isEmpty) {
      return _emptyChecklistGroup(
        _checklistSource == 'included'
            ? _t(
                'No included lists are available for this account yet.',
                'لا توجد قوائم مضمنة متاحة لهذا الحساب حاليًا.',
              )
            : _t(
                'No premium lists are available.',
                'لا توجد قوائم مدفوعة متاحة.',
              ),
      );
    }

    return Column(
      children: [
        for (final template in rows)
          _checklistTile(
            title: template.nameFor(widget.language),
            subtitle: _t(
              '${template.itemCount} items · ${template.languages.length} languages',
              '${template.itemCount} بند · ${template.languages.length} لغات',
            ),
            selected: _selectedLibraryTemplateId == template.id,
            enabled: template.canAccess || template.isInstalled,
            badge: template.isInstalled
                ? _t('Installed', 'مثبتة')
                : template.canAccess
                ? _t('Available', 'متاحة')
                : _t('Purchase required', 'تتطلب شراء'),
            onTap: () =>
                setState(() => _selectedLibraryTemplateId = template.id),
          ),
      ],
    );
  }

  Widget _emptyChecklistGroup(String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 14),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Icon(Icons.info_outline_rounded, size: 20),
          const SizedBox(width: 8),
          Expanded(child: Text(text)),
        ],
      ),
    );
  }

  Widget _checklistTile({
    required String title,
    required String subtitle,
    required bool selected,
    required bool enabled,
    required String badge,
    required VoidCallback onTap,
  }) {
    final colors = Theme.of(context).colorScheme;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Material(
        color: selected
            ? colors.primaryContainer.withValues(alpha: 0.55)
            : colors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: BorderSide(
            color: selected ? colors.primary : colors.outlineVariant,
          ),
        ),
        child: ListTile(
          enabled: enabled,
          onTap: enabled ? onTap : null,
          leading: Icon(
            selected
                ? Icons.check_circle_rounded
                : Icons.check_circle_outline_rounded,
            color: selected ? colors.primary : null,
          ),
          title: Text(
            title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontWeight: FontWeight.w800),
          ),
          subtitle: Text(
            subtitle,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          trailing: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: colors.surfaceContainerHighest,
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(badge, style: Theme.of(context).textTheme.labelSmall),
          ),
        ),
      ),
    );
  }

  Future<ChecklistTemplate> _resolveFirstTemplate() async {
    if (_checklistSource == 'my') {
      final template = _selectedMyTemplate;
      if (template == null) {
        throw StateError('Select a checklist');
      }
      return template;
    }

    if (_checklistSource == 'custom') {
      if (_customChecklistEn.text.trim().length < 2) {
        throw StateError('Checklist name is required');
      }
      return ref
          .read(catalogRepositoryProvider)
          .createOrganizationCustomTemplate(
            nameEn: _customChecklistEn.text,
            nameAr: _customChecklistAr.text,
          );
    }

    final organizationId = widget.profile.homeOrganizationId;
    final library = _selectedLibraryTemplate;
    if (organizationId == null || library == null) {
      throw StateError('Select a checklist');
    }
    if (!library.canAccess && !library.isInstalled) {
      throw StateError('Checklist purchase is required');
    }

    final installedId = library.installedTemplateId;
    final templateId =
        installedId ??
        await ref
            .read(checklistLibraryRepositoryProvider)
            .installTemplate(
              libraryTemplateId: library.id,
              organizationId: organizationId,
            );
    final template = await ref
        .read(catalogRepositoryProvider)
        .getTemplateById(templateId);
    if (template == null) {
      throw StateError('Checklist installation failed');
    }
    return template;
  }

  Future<void> _complete() async {
    if (!_formKey.currentState!.validate() || _busy) return;

    if (_checklistSource == 'premium') {
      final selected = _selectedLibraryTemplate;
      if (selected != null && !selected.canAccess && !selected.isInstalled) {
        setState(
          () => _message = _t(
            'This premium checklist requires purchase. Choose another checklist or create a custom one.',
            'هذه القائمة المدفوعة تتطلب شراءها. اختر قائمة أخرى أو أنشئ قائمة مخصصة.',
          ),
        );
        return;
      }
    }

    setState(() {
      _busy = true;
      _message = null;
    });

    try {
      final template = await _resolveFirstTemplate();
      await ref
          .read(organizationRepositoryProvider)
          .completeInitialCompanySetup(
            siteNameEn: _siteEn.text,
            siteNameAr: _siteAr.text,
            buildingCode: _buildingCode.text,
            buildingNameEn: _buildingEn.text,
            buildingNameAr: _buildingAr.text,
            floorCode: _floorCode.text,
            floorNameEn: _floorEn.text,
            floorNameAr: _floorAr.text,
            floorLevel: int.tryParse(_floorLevel.text.trim()),
            areaCode: _areaCode.text,
            areaNameEn: _areaEn.text,
            areaNameAr: _areaAr.text,
            areaType: _areaType,
            templateId: template.id,
            checklistNameEn: template.nameEn,
            checklistNameAr: template.nameAr,
            serviceTypeCode: _serviceTypeForArea(),
          );
      widget.onCompleted();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_t('Company setup', 'إعداد الشركة')),
        actions: [
          TextButton(
            onPressed: () => ref.read(authRepositoryProvider).signOut(),
            child: Text(_t('Sign out', 'خروج')),
          ),
        ],
      ),
      body: SafeArea(
        top: false,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 36),
            children: [
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 760),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        _t(
                          'Set up your first working checklist',
                          'أعد أول قائمة فحص جاهزة للعمل',
                        ),
                        textAlign: TextAlign.center,
                        style: Theme.of(context).textTheme.headlineSmall
                            ?.copyWith(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        _t(
                          'Create one complete Site → Building → Floor → Area → Checklist path. You can expand the structure later.',
                          'أنشئ مسارًا كاملًا: موقع ← مبنى ← طابق ← منطقة ← قائمة فحص. ويمكنك توسيع الهيكل لاحقًا.',
                        ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      _section(
                        context,
                        number: 1,
                        title: _t('Site', 'الموقع'),
                        icon: Icons.location_city_outlined,
                        children: [
                          _field(
                            _siteEn,
                            _t('Site name', 'اسم الموقع بالإنجليزية'),
                          ),
                          const SizedBox(height: 10),
                          _field(
                            _siteAr,
                            _t(
                              'Arabic name (optional)',
                              'اسم الموقع بالعربية (اختياري)',
                            ),
                            required: false,
                          ),
                        ],
                      ),
                      _section(
                        context,
                        number: 2,
                        title: _t('Building', 'المبنى'),
                        icon: Icons.apartment_outlined,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                flex: 2,
                                child: _field(
                                  _buildingCode,
                                  _t('Code', 'الرمز'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 5,
                                child: _field(
                                  _buildingEn,
                                  _t('Building name', 'اسم المبنى'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _field(
                            _buildingAr,
                            _t(
                              'Arabic name (optional)',
                              'الاسم بالعربية (اختياري)',
                            ),
                            required: false,
                          ),
                        ],
                      ),
                      _section(
                        context,
                        number: 3,
                        title: _t('Floor', 'الطابق'),
                        icon: Icons.layers_outlined,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _field(_floorCode, _t('Code', 'الرمز')),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 3,
                                child: _field(
                                  _floorEn,
                                  _t('Floor name', 'اسم الطابق'),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _field(
                                  _floorLevel,
                                  _t('Level', 'المستوى'),
                                  required: false,
                                  keyboardType: TextInputType.number,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _field(
                            _floorAr,
                            _t(
                              'Arabic name (optional)',
                              'الاسم بالعربية (اختياري)',
                            ),
                            required: false,
                          ),
                        ],
                      ),
                      _section(
                        context,
                        number: 4,
                        title: _t('Area', 'المنطقة'),
                        icon: Icons.grid_view_outlined,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: _field(_areaCode, _t('Code', 'الرمز')),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                flex: 3,
                                child: _field(
                                  _areaEn,
                                  _t('Area name', 'اسم المنطقة'),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          _field(
                            _areaAr,
                            _t(
                              'Arabic name (optional)',
                              'الاسم بالعربية (اختياري)',
                            ),
                            required: false,
                          ),
                          const SizedBox(height: 10),
                          DropdownButtonFormField<String>(
                            initialValue: _areaType,
                            decoration: InputDecoration(
                              labelText: _t('Area type', 'نوع المنطقة'),
                              border: const OutlineInputBorder(),
                              isDense: true,
                            ),
                            items: [
                              DropdownMenuItem(
                                value: 'washroom',
                                child: Text(_t('Washroom', 'حمام')),
                              ),
                              DropdownMenuItem(
                                value: 'pantry',
                                child: Text(_t('Pantry', 'بانتري')),
                              ),
                              DropdownMenuItem(
                                value: 'office',
                                child: Text(_t('Office', 'مكتب')),
                              ),
                              DropdownMenuItem(
                                value: 'kitchen',
                                child: Text(_t('Kitchen', 'مطبخ')),
                              ),
                              DropdownMenuItem(
                                value: 'plant_room',
                                child: Text(_t('Plant room', 'غرفة معدات')),
                              ),
                              DropdownMenuItem(
                                value: 'prayer_hall',
                                child: Text(_t('Prayer hall', 'مصلى')),
                              ),
                              DropdownMenuItem(
                                value: 'other',
                                child: Text(_t('Other', 'أخرى')),
                              ),
                            ],
                            onChanged: (value) {
                              if (value != null) {
                                setState(() => _areaType = value);
                              }
                            },
                          ),
                        ],
                      ),
                      _section(
                        context,
                        number: 5,
                        title: _t(
                          'Add your first checklist',
                          'أضف أول قائمة فحص',
                        ),
                        icon: Icons.fact_check_outlined,
                        children: [
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              _sourceChip(
                                'my',
                                _t('My', 'قوائمي'),
                                Icons.folder_copy_outlined,
                              ),
                              _sourceChip(
                                'included',
                                _t('Included', 'مضمنة'),
                                Icons.check_circle_outline_rounded,
                              ),
                              _sourceChip(
                                'premium',
                                _t('Premium', 'مدفوعة'),
                                Icons.workspace_premium_outlined,
                              ),
                              _sourceChip(
                                'custom',
                                _t('Create custom', 'إنشاء مخصصة'),
                                Icons.add_box_outlined,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          _templateList(),
                        ],
                      ),
                      if (_message != null) ...[
                        const SizedBox(height: 4),
                        Text(
                          _message!,
                          style: TextStyle(
                            color: Theme.of(context).colorScheme.error,
                          ),
                        ),
                        const SizedBox(height: 10),
                      ],
                      FilledButton.icon(
                        onPressed: _busy || _checklistsLoading
                            ? null
                            : _complete,
                        icon: _busy
                            ? const SizedBox.square(
                                dimension: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.rocket_launch_outlined),
                        label: Text(
                          _t(
                            'Create location, checklist & open CheckAdmin',
                            'إنشاء الموقع والقائمة وفتح CheckAdmin',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
