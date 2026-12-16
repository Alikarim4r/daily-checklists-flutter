import 'package:checklist_admin/screens/checklist_filter_workbench.dart';
import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter_test/flutter_test.dart';

LocationScopeLeaf _leaf(String id) => LocationScopeLeaf(
  organizationId: 'org',
  organizationNameEn: 'Organization',
  siteId: 'site',
  siteNameEn: 'HQ',
  buildingId: 'building',
  buildingCode: 'B1',
  buildingNameEn: 'Building 1',
  floorId: 'floor',
  floorCode: 'GF',
  floorNameEn: 'Ground Floor',
  areaId: 'area-$id',
  areaCode: id,
  areaNameEn: 'Area $id',
  assignmentId: id,
  checklistNameEn: 'Checklist $id',
  serviceTypeCode: 'cleaning',
  serviceTypeNameEn: 'Cleaning',
  serviceTypeNameAr: 'النظافة',
  legacySiteId: 'legacy-$id',
);

void main() {
  final leaves = [_leaf('a'), _leaf('b'), _leaf('c'), _leaf('d')];

  test('pinned checklists come first and keep their order', () {
    final ordered = orderPinnedFirst(leaves, {'c', 'b'});
    expect(ordered.map((l) => l.assignmentId), ['b', 'c', 'a', 'd']);
  });

  test('no pins leaves the order unchanged', () {
    expect(orderPinnedFirst(leaves, {}).map((l) => l.assignmentId), [
      'a',
      'b',
      'c',
      'd',
    ]);
  });

  test('a pin that is no longer visible does not add a row', () {
    expect(orderPinnedFirst(leaves.take(2).toList(), {'d'}).length, 2);
  });

  test('bulk actions only use selected checklists that are still shown', () {
    final visible = [leaves[0], leaves[2]];
    final chosen = selectedVisibleLeaves(visible, {'a', 'b', 'c'});
    expect(chosen.map((l) => l.assignmentId), ['a', 'c']);
  });
}
