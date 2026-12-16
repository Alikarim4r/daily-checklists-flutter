import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../design/checkadmin_errors.dart';
import '../design/checkadmin_tokens.dart';
import '../design/checkadmin_widgets.dart';

class StructureV2Tab extends ConsumerStatefulWidget {
  const StructureV2Tab({
    super.key,
    required this.profile,
    required this.language,
  });

  final Profile profile;
  final String language;

  @override
  ConsumerState<StructureV2Tab> createState() => _StructureV2TabState();
}

class _StructureV2TabState extends ConsumerState<StructureV2Tab> {
  List<Organization> _orgs = const [];
  List<Zone> _zones = const [];
  List<ChecklistSite> _sites = const [];
  List<FacilityBuilding> _buildings = const [];
  List<FacilityFloor> _floors = const [];
  List<FacilityArea> _areas = const [];

  String? _orgId;
  String? _zoneId;
  String? _siteId;
  String? _buildingId;
  String? _floorId;

  bool _loading = true;
  String? _message;

  bool get ar => widget.language == 'ar';
  String _t(String en, String arText) => ar ? arText : en;

  Organization? get _org =>
      _orgs.where((value) => value.id == _orgId).firstOrNull;
  Zone? get _zone => _zones.where((value) => value.id == _zoneId).firstOrNull;
  ChecklistSite? get _site =>
      _sites.where((value) => value.id == _siteId).firstOrNull;
  FacilityBuilding? get _building =>
      _buildings.where((value) => value.id == _buildingId).firstOrNull;
  FacilityFloor? get _floor =>
      _floors.where((value) => value.id == _floorId).firstOrNull;

  bool get _canManageOrg => widget.profile.canManageOrganizations;
  bool get _canManageStructure => widget.profile.canManageStructure;

  @override
  void initState() {
    super.initState();
    _loadRoot();
  }

  Future<void> _loadRoot() async {
    setState(() {
      _loading = true;
      _message = null;
    });
    try {
      final results = await Future.wait<Object>([
        ref.read(organizationRepositoryProvider).listOrganizations(),
        ref.read(organizationRepositoryProvider).listAllZones(),
        ref.read(siteRepositoryProvider).listAllSites(),
      ]);
      final orgs = results[0] as List<Organization>;
      final zones = results[1] as List<Zone>;
      final allSites = results[2] as List<ChecklistSite>;
      final preferredOrg = widget.profile.homeOrganizationId;
      final nextOrg = _orgId != null && orgs.any((o) => o.id == _orgId)
          ? _orgId
          : preferredOrg != null && orgs.any((o) => o.id == preferredOrg)
          ? preferredOrg
          : orgs.firstOrNull?.id;

      final sites = allSites
          .where(
            (site) =>
                site.parentSiteId == null && site.buildingCode.trim().isEmpty,
          )
          .toList();

      if (!mounted) return;
      setState(() {
        _orgs = orgs;
        _zones = zones;
        _sites = sites;
        _orgId = nextOrg;
        if (_zoneId != null &&
            !zones.any((z) => z.id == _zoneId && z.organizationId == nextOrg)) {
          _zoneId = null;
        }
        if (_siteId != null &&
            !sites.any((s) => s.id == _siteId && s.organizationId == nextOrg)) {
          _siteId = null;
        }
      });
      await _loadBuildings();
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

  Future<void> _loadBuildings() async {
    final site = _site;
    if (site == null) {
      if (mounted) {
        setState(() {
          _buildings = const [];
          _floors = const [];
          _areas = const [];
          _buildingId = null;
          _floorId = null;
        });
      }
      return;
    }
    try {
      final rows = await ref
          .read(locationHierarchyRepositoryProvider)
          .listBuildings(siteId: site.id, activeOnly: false);
      if (!mounted) return;
      setState(() {
        _buildings = rows;
        if (_buildingId != null && !rows.any((b) => b.id == _buildingId)) {
          _buildingId = null;
        }
      });
      await _loadFloors();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _loadFloors() async {
    final building = _building;
    if (building == null) {
      if (mounted) {
        setState(() {
          _floors = const [];
          _areas = const [];
          _floorId = null;
        });
      }
      return;
    }
    try {
      final rows = await ref
          .read(locationHierarchyRepositoryProvider)
          .listFloors(buildingId: building.id, activeOnly: false);
      if (!mounted) return;
      setState(() {
        _floors = rows;
        if (_floorId != null && !rows.any((f) => f.id == _floorId)) {
          _floorId = null;
        }
      });
      await _loadAreas();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _loadAreas() async {
    final floor = _floor;
    if (floor == null) {
      if (mounted) setState(() => _areas = const []);
      return;
    }
    try {
      final rows = await ref
          .read(locationHierarchyRepositoryProvider)
          .listAreas(floorId: floor.id, activeOnly: false);
      if (mounted) setState(() => _areas = rows);
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  List<Zone> get _visibleZones => [
    for (final zone in _zones)
      if (zone.organizationId == _orgId) zone,
  ];

  List<ChecklistSite> get _visibleSites => [
    for (final site in _sites)
      if (site.organizationId == _orgId &&
          (_zoneId == null || site.zoneId == _zoneId))
        site,
  ];

  Future<_NameCodeResult?> _nameCodeDialog({
    required String title,
    String code = '',
    String nameEn = '',
    String nameAr = '',
    String? extraLabel,
    String extra = '',
    bool allowInactive = false,
    bool isActive = true,
  }) async {
    final codeCtrl = TextEditingController(text: code);
    final enCtrl = TextEditingController(text: nameEn);
    final arCtrl = TextEditingController(text: nameAr);
    final extraCtrl = TextEditingController(text: extra);
    var active = isActive;
    final result = await showDialog<_NameCodeResult>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          scrollable: true,
          title: Text(title),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: codeCtrl,
                  decoration: InputDecoration(
                    labelText: _t('Code', 'الرمز'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: enCtrl,
                  decoration: InputDecoration(
                    labelText: _t('Name (English)', 'الاسم بالإنجليزية'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: arCtrl,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: _t('Name (Arabic)', 'الاسم بالعربية'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                if (extraLabel != null) ...[
                  const SizedBox(height: 10),
                  TextField(
                    controller: extraCtrl,
                    decoration: InputDecoration(
                      labelText: extraLabel,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                ],
                if (allowInactive) ...[
                  const SizedBox(height: 8),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: active,
                    title: Text(_t('Active', 'نشط')),
                    onChanged: (value) => setLocal(() => active = value),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(_t('Cancel', 'إلغاء')),
            ),
            FilledButton(
              onPressed: () {
                if (codeCtrl.text.trim().isEmpty ||
                    enCtrl.text.trim().isEmpty) {
                  return;
                }
                Navigator.pop(
                  context,
                  _NameCodeResult(
                    code: codeCtrl.text.trim(),
                    nameEn: enCtrl.text.trim(),
                    nameAr: arCtrl.text.trim(),
                    extra: extraCtrl.text.trim(),
                    isActive: active,
                  ),
                );
              },
              child: Text(_t('Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    codeCtrl.dispose();
    enCtrl.dispose();
    arCtrl.dispose();
    extraCtrl.dispose();
    return result;
  }

  Future<void> _addOrganization() async {
    if (!_canManageOrg) return;
    final result = await _nameCodeDialog(
      title: _t('Add organization', 'إضافة منظمة'),
      code: 'ORG',
    );
    if (result == null) return;
    try {
      final created = await ref
          .read(organizationRepositoryProvider)
          .create(
            Organization(
              id: '',
              nameEn: result.nameEn,
              nameAr: result.nameAr.isEmpty ? result.nameEn : result.nameAr,
            ),
          );
      setState(() {
        _orgId = created.id;
        _zoneId = null;
        _siteId = null;
      });
      await _loadRoot();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _addZone() async {
    final org = _org;
    if (org == null || !_canManageStructure) return;
    final result = await _nameCodeDialog(title: _t('Add zone', 'إضافة منطقة'));
    if (result == null) return;
    try {
      final zone = await ref
          .read(organizationRepositoryProvider)
          .createZone(
            Zone(
              id: '',
              organizationId: org.id,
              code: result.code.toLowerCase(),
              nameEn: result.nameEn,
              nameAr: result.nameAr,
            ),
          );
      setState(() => _zoneId = zone.id);
      await _loadRoot();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _editZone(Zone zone) async {
    if (!_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Edit zone', 'تعديل المنطقة'),
      code: zone.code,
      nameEn: zone.nameEn,
      nameAr: zone.nameAr ?? '',
      allowInactive: true,
      isActive: zone.isActive,
    );
    if (result == null) return;
    try {
      await ref
          .read(organizationRepositoryProvider)
          .updateZone(
            zone.copyWith(
              code: result.code.toLowerCase(),
              nameEn: result.nameEn,
              nameAr: result.nameAr,
              isActive: result.isActive,
            ),
          );
      await _loadRoot();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _addSite() async {
    final org = _org;
    if (org == null || !_canManageStructure) return;
    final en = TextEditingController();
    final arCtrl = TextEditingController();
    String? zoneId = _zoneId;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          scrollable: true,
          title: Text(_t('Add site', 'إضافة موقع')),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: zoneId,
                  decoration: InputDecoration(
                    labelText: _t('Zone (optional)', 'المنطقة (اختيارية)'),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(_t('No zone', 'بدون منطقة')),
                    ),
                    for (final zone in _visibleZones)
                      DropdownMenuItem<String?>(
                        value: zone.id,
                        child: Text(zone.nameFor(widget.language)),
                      ),
                  ],
                  onChanged: (value) => setLocal(() => zoneId = value),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: en,
                  decoration: InputDecoration(
                    labelText: _t('Site name', 'اسم الموقع بالإنجليزية'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: arCtrl,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: _t('Site name in Arabic', 'اسم الموقع بالعربية'),
                    border: const OutlineInputBorder(),
                  ),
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
              onPressed: () =>
                  Navigator.pop(context, en.text.trim().isNotEmpty),
              child: Text(_t('Create', 'إنشاء')),
            ),
          ],
        ),
      ),
    );
    if (ok != true) {
      en.dispose();
      arCtrl.dispose();
      return;
    }
    try {
      final site = await ref
          .read(siteRepositoryProvider)
          .createSite(
            organizationId: org.id,
            zoneId: zoneId,
            nameEn: en.text.trim(),
            nameAr: arCtrl.text.trim().isEmpty
                ? en.text.trim()
                : arCtrl.text.trim(),
            buildingCode: null,
            location: en.text.trim(),
            siteType: 'other',
          );
      if (mounted) {
        setState(() {
          _zoneId = zoneId;
          _siteId = site.id;
          _buildingId = null;
          _floorId = null;
        });
      }
      await _loadRoot();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    } finally {
      en.dispose();
      arCtrl.dispose();
    }
  }

  Future<void> _editSite(ChecklistSite site) async {
    if (!_canManageStructure) return;
    final en = TextEditingController(text: site.nameEn);
    final arCtrl = TextEditingController(text: site.nameAr);
    String? zoneId = site.zoneId;
    var active = site.isActive;
    final ok = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          scrollable: true,
          title: Text(_t('Edit site', 'تعديل الموقع')),
          content: SizedBox(
            width: 460,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String?>(
                  initialValue: zoneId,
                  decoration: InputDecoration(
                    labelText: _t('Zone (optional)', 'المنطقة (اختيارية)'),
                    border: const OutlineInputBorder(),
                  ),
                  items: [
                    DropdownMenuItem<String?>(
                      value: null,
                      child: Text(_t('No zone', 'بدون منطقة')),
                    ),
                    for (final zone in _zones.where(
                      (z) => z.organizationId == site.organizationId,
                    ))
                      DropdownMenuItem<String?>(
                        value: zone.id,
                        child: Text(zone.nameFor(widget.language)),
                      ),
                  ],
                  onChanged: (value) => setLocal(() => zoneId = value),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: en,
                  decoration: InputDecoration(
                    labelText: _t('Site name', 'اسم الموقع'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: arCtrl,
                  textDirection: TextDirection.rtl,
                  decoration: InputDecoration(
                    labelText: _t('Arabic name', 'الاسم بالعربية'),
                    border: const OutlineInputBorder(),
                  ),
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  value: active,
                  title: Text(_t('Active', 'نشط')),
                  onChanged: (value) => setLocal(() => active = value),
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
              onPressed: () =>
                  Navigator.pop(context, en.text.trim().isNotEmpty),
              child: Text(_t('Save', 'حفظ')),
            ),
          ],
        ),
      ),
    );
    if (ok == true) {
      try {
        await ref
            .read(siteRepositoryProvider)
            .updateSite(
              id: site.id,
              zoneId: zoneId,
              parentSiteId: null,
              nameEn: en.text.trim(),
              nameAr: arCtrl.text.trim().isEmpty
                  ? en.text.trim()
                  : arCtrl.text.trim(),
              buildingCode: null,
              pin: site.pin,
              checklistType: site.checklistType,
              location: en.text.trim(),
              isActive: active,
            );
        await _loadRoot();
      } catch (error) {
        if (mounted) {
          setState(
            () => _message = checkAdminUserMessage(error, widget.language),
          );
        }
      }
    }
    en.dispose();
    arCtrl.dispose();
  }

  Future<void> _addBuilding() async {
    final site = _site;
    if (site == null || !_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Add building', 'إضافة مبنى'),
    );
    if (result == null) return;
    try {
      final building = await ref
          .read(locationHierarchyRepositoryProvider)
          .createBuilding(
            siteId: site.id,
            code: result.code,
            nameEn: result.nameEn,
            nameAr: result.nameAr,
          );
      setState(() {
        _buildingId = building.id;
        _floorId = null;
      });
      await _loadBuildings();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _editBuilding(FacilityBuilding building) async {
    if (!_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Edit building', 'تعديل المبنى'),
      code: building.code,
      nameEn: building.nameEn,
      nameAr: building.nameAr ?? '',
      allowInactive: true,
      isActive: building.isActive,
    );
    if (result == null) return;
    try {
      await ref
          .read(locationHierarchyRepositoryProvider)
          .updateBuilding(
            building: building,
            code: result.code,
            nameEn: result.nameEn,
            nameAr: result.nameAr,
            isActive: result.isActive,
          );
      await _loadBuildings();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _addFloor() async {
    final building = _building;
    if (building == null || !_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Add floor', 'إضافة دور'),
      extraLabel: _t('Level number (optional)', 'رقم المستوى (اختياري)'),
    );
    if (result == null) return;
    try {
      final floor = await ref
          .read(locationHierarchyRepositoryProvider)
          .createFloor(
            buildingId: building.id,
            code: result.code,
            nameEn: result.nameEn,
            nameAr: result.nameAr,
            levelNumber: int.tryParse(result.extra),
          );
      setState(() => _floorId = floor.id);
      await _loadFloors();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _editFloor(FacilityFloor floor) async {
    if (!_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Edit floor', 'تعديل الدور'),
      code: floor.code,
      nameEn: floor.nameEn,
      nameAr: floor.nameAr ?? '',
      extraLabel: _t('Level number (optional)', 'رقم المستوى (اختياري)'),
      extra: floor.levelNumber?.toString() ?? '',
      allowInactive: true,
      isActive: floor.isActive,
    );
    if (result == null) return;
    try {
      await ref
          .read(locationHierarchyRepositoryProvider)
          .updateFloor(
            floor: floor,
            code: result.code,
            nameEn: result.nameEn,
            nameAr: result.nameAr,
            levelNumber: int.tryParse(result.extra),
            isActive: result.isActive,
          );
      await _loadFloors();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _addArea() async {
    final floor = _floor;
    if (floor == null || !_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Add area', 'إضافة مساحة'),
      extraLabel: _t(
        'Area type (washroom, pantry, office...)',
        'نوع المساحة (حمام، مخزن، مكتب...)',
      ),
      extra: 'other',
    );
    if (result == null) return;
    try {
      await ref
          .read(locationHierarchyRepositoryProvider)
          .createArea(
            floorId: floor.id,
            code: result.code,
            nameEn: result.nameEn,
            nameAr: result.nameAr,
            areaType: result.extra,
          );
      await _loadAreas();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Future<void> _editArea(FacilityArea area) async {
    if (!_canManageStructure) return;
    final result = await _nameCodeDialog(
      title: _t('Edit area', 'تعديل المساحة'),
      code: area.code,
      nameEn: area.nameEn,
      nameAr: area.nameAr ?? '',
      extraLabel: _t('Area type', 'نوع المساحة'),
      extra: area.areaType,
      allowInactive: true,
      isActive: area.isActive,
    );
    if (result == null) return;
    try {
      await ref
          .read(locationHierarchyRepositoryProvider)
          .updateArea(
            area: area,
            code: result.code,
            nameEn: result.nameEn,
            nameAr: result.nameAr,
            areaType: result.extra,
            isActive: result.isActive,
          );
      await _loadAreas();
    } catch (error) {
      if (mounted) {
        setState(
          () => _message = checkAdminUserMessage(error, widget.language),
        );
      }
    }
  }

  Widget _section<T>({
    required String title,
    required IconData icon,
    required List<T> items,
    required String Function(T) label,
    String Function(T)? subtitle,
    required String? selectedId,
    required String Function(T) idOf,
    required ValueChanged<T> onSelect,
    VoidCallback? onAdd,
    ValueChanged<T>? onEdit,
    String? emptyText,
  }) {
    return CaPanel(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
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
              if (onAdd != null)
                IconButton(
                  tooltip: _t('Add', 'إضافة'),
                  onPressed: onAdd,
                  icon: const Icon(Icons.add_circle_outline_rounded),
                ),
            ],
          ),
          const SizedBox(height: 8),
          if (items.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                emptyText ?? _t('Nothing here yet.', 'لا توجد عناصر بعد.'),
                style: Theme.of(context).textTheme.bodySmall,
              ),
            )
          else
            for (final item in items)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Material(
                  color: selectedId == idOf(item)
                      ? Theme.of(
                          context,
                        ).colorScheme.primaryContainer.withValues(alpha: .55)
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(CaRadius.control),
                  child: ListTile(
                    dense: true,
                    leading: selectedId == idOf(item)
                        ? const Icon(Icons.radio_button_checked_rounded)
                        : const Icon(Icons.radio_button_unchecked_rounded),
                    title: Text(label(item)),
                    subtitle: subtitle == null ? null : Text(subtitle(item)),
                    onTap: () => onSelect(item),
                    trailing: onEdit == null
                        ? null
                        : IconButton(
                            tooltip: _t('Edit', 'تعديل'),
                            onPressed: () => onEdit(item),
                            icon: const Icon(Icons.edit_outlined, size: 18),
                          ),
                  ),
                ),
              ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final zones = _visibleZones;
    final sites = _visibleSites;
    final org = _org;

    return RefreshIndicator(
      onRefresh: _loadRoot,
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
                label: _t('Zone', 'المنطقة'),
                value:
                    _zone?.nameFor(widget.language) ??
                    _t('All / no zone', 'الكل / بدون منطقة'),
              ),
              CaContextField(
                label: _t('Site', 'الموقع'),
                value: _site?.nameFor(widget.language) ?? '—',
              ),
              CaContextField(
                label: _t('Building', 'المبنى'),
                value: _building?.nameFor(widget.language) ?? '—',
              ),
              CaContextField(
                label: _t('Floor', 'الدور'),
                value: _floor?.nameFor(widget.language) ?? '—',
              ),
            ],
          ),
          if (_message != null) ...[
            const SizedBox(height: 10),
            CaInlineNotice(message: _message!, tone: CaTone.warning),
          ],
          const SizedBox(height: 12),
          _section<Organization>(
            title: _t('Organizations', 'المنظمات'),
            icon: Icons.domain_outlined,
            items: _orgs,
            label: (item) => item.nameFor(widget.language),
            subtitle: (item) => item.isActive
                ? _t('Active', 'نشطة')
                : _t('Inactive', 'غير نشطة'),
            selectedId: _orgId,
            idOf: (item) => item.id,
            onSelect: (item) {
              setState(() {
                _orgId = item.id;
                _zoneId = null;
                _siteId = null;
                _buildingId = null;
                _floorId = null;
                _buildings = const [];
                _floors = const [];
                _areas = const [];
              });
            },
            onAdd: _canManageOrg ? _addOrganization : null,
          ),
          const SizedBox(height: 10),
          _section<Zone>(
            title: _t('Zones (optional)', 'المناطق (اختيارية)'),
            icon: Icons.map_outlined,
            items: zones,
            label: (item) => item.nameFor(widget.language),
            subtitle: (item) => item.code,
            selectedId: _zoneId,
            idOf: (item) => item.id,
            onSelect: (item) {
              setState(() {
                _zoneId = _zoneId == item.id ? null : item.id;
                _siteId = null;
                _buildingId = null;
                _floorId = null;
                _buildings = const [];
                _floors = const [];
                _areas = const [];
              });
            },
            onAdd: org != null && _canManageStructure ? _addZone : null,
            onEdit: _canManageStructure ? _editZone : null,
            emptyText: _t(
              'Zones are optional. Sites can be created directly under the organization.',
              'المناطق اختيارية ويمكن إنشاء المواقع مباشرة تحت المنظمة.',
            ),
          ),
          const SizedBox(height: 10),
          _section<ChecklistSite>(
            title: _t('Sites', 'المواقع'),
            icon: Icons.location_city_outlined,
            items: sites,
            label: (item) => item.nameFor(widget.language),
            subtitle: (item) => item.zoneId == null
                ? _t('No zone', 'بدون منطقة')
                : (_zones
                          .where((z) => z.id == item.zoneId)
                          .firstOrNull
                          ?.nameFor(widget.language) ??
                      ''),
            selectedId: _siteId,
            idOf: (item) => item.id,
            onSelect: (item) {
              setState(() {
                _siteId = item.id;
                _buildingId = null;
                _floorId = null;
              });
              _loadBuildings();
            },
            onAdd: org != null && _canManageStructure ? _addSite : null,
            onEdit: _canManageStructure ? _editSite : null,
          ),
          const SizedBox(height: 10),
          _section<FacilityBuilding>(
            title: _t('Buildings', 'المباني'),
            icon: Icons.apartment_outlined,
            items: _buildings,
            label: (item) => item.nameFor(widget.language),
            subtitle: (item) =>
                '${item.code} · ${item.isActive ? _t('Active', 'نشط') : _t('Inactive', 'غير نشط')}',
            selectedId: _buildingId,
            idOf: (item) => item.id,
            onSelect: (item) {
              setState(() {
                _buildingId = item.id;
                _floorId = null;
              });
              _loadFloors();
            },
            onAdd: _site != null && _canManageStructure ? _addBuilding : null,
            onEdit: _canManageStructure ? _editBuilding : null,
          ),
          const SizedBox(height: 10),
          _section<FacilityFloor>(
            title: _t('Floors', 'الأدوار'),
            icon: Icons.layers_outlined,
            items: _floors,
            label: (item) => item.nameFor(widget.language),
            subtitle: (item) => item.code,
            selectedId: _floorId,
            idOf: (item) => item.id,
            onSelect: (item) {
              setState(() => _floorId = item.id);
              _loadAreas();
            },
            onAdd: _building != null && _canManageStructure ? _addFloor : null,
            onEdit: _canManageStructure ? _editFloor : null,
          ),
          const SizedBox(height: 10),
          _section<FacilityArea>(
            title: _t('Areas', 'المساحات'),
            icon: Icons.grid_view_outlined,
            items: _areas,
            label: (item) => item.nameFor(widget.language),
            subtitle: (item) => '${item.code} · ${item.areaType}',
            selectedId: null,
            idOf: (item) => item.id,
            onSelect: (_) {},
            onAdd: _floor != null && _canManageStructure ? _addArea : null,
            onEdit: _canManageStructure ? _editArea : null,
            emptyText: _floor == null
                ? _t(
                    'Select a floor to manage its areas.',
                    'اختر دورًا لإدارة المساحات داخله.',
                  )
                : _t('No areas yet.', 'لا توجد مساحات بعد.'),
          ),
        ],
      ),
    );
  }
}

class _NameCodeResult {
  const _NameCodeResult({
    required this.code,
    required this.nameEn,
    required this.nameAr,
    required this.extra,
    required this.isActive,
  });

  final String code;
  final String nameEn;
  final String nameAr;
  final String extra;
  final bool isActive;
}
