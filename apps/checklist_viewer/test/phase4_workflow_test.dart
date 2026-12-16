import 'dart:io';

import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('approved reopen permission is explicit and server-backed', () {
    final ordinary = Profile.fromJson({
      'id': 'u1',
      'full_name': 'Reviewer',
      'email': 'reviewer@example.com',
      'role': 'site_admin',
      'is_active': true,
      'approval_status': 'approved',
      'can_reopen_approved_inspections': false,
    });
    final permitted = Profile.fromJson({
      'id': 'u2',
      'full_name': 'Special Reviewer',
      'email': 'special@example.com',
      'role': 'site_admin',
      'is_active': true,
      'approval_status': 'approved',
      'can_reopen_approved_inspections': true,
    });
    expect(ordinary.canReopenApproved, isFalse);
    expect(permitted.canReopenApproved, isTrue);
  });

  test('returned inspection carries selected correction items', () {
    final inspection = Inspection.fromJson({
      'id': 'inspection',
      'site_id': 'site',
      'building_code': 'B1',
      'inspection_date': '2026-10-06',
      'status': 'draft',
      'review_status': 'returned',
      'workflow_note': 'Correct selected items',
      'return_item_indexes': [2, 7],
      'reopen_count': 1,
    });
    expect(inspection.isReturned, isTrue);
    expect(inspection.returnItemIndexes, [2, 7]);
    expect(inspection.reopenCount, 1);
  });

  test('canonical hierarchy wins over legacy report labels', () {
    final inspection = Inspection.fromJson({
      'id': 'inspection',
      'site_id': 'legacy-site',
      'building_id': 'building',
      'floor_id': 'floor',
      'area_id': 'area',
      'building_code': 'OLD-BLDG',
      'floor_label': 'OLD-FLOOR',
      'inspection_date': '2026-10-06',
      '_hierarchy_site_name_en': 'Headquarters',
      '_hierarchy_building_name_en': 'Building 1',
      '_hierarchy_floor_name_en': 'Ground Floor',
      '_hierarchy_area_name_en': 'Washrooms',
    });
    expect(inspection.hierarchySiteNameFor('en'), 'Headquarters');
    expect(inspection.hierarchyBuildingFor('en'), 'Building 1');
    expect(inspection.hierarchyFloorFor('en'), 'Ground Floor');
    expect(inspection.hierarchyAreaFor('en'), 'Washrooms');
  });

  test('phase 4 migration locks submitted edits and audits reopen', () {
    final migration = File(
      '../../supabase/migrations/20261006110000_phase4_final_workflow.sql',
    ).readAsStringSync();
    expect(migration, contains("v_review_status in ('draft', 'returned')"));
    expect(migration, contains('select at least one checklist item to return'));
    expect(migration, contains('special reopen permission is required'));
    expect(migration, contains("'inspection.reopened'"));
    expect(migration, contains('return_item_indexes'));
  });
}
