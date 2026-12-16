import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter_test/flutter_test.dart';

LocationScopeLeaf leaf({
  required String organizationId,
  required String organizationName,
  String? zoneId,
  String? zoneName,
  required String siteId,
  required String siteName,
  required String buildingId,
  required String buildingName,
  required String floorId,
  required String floorName,
  required String areaId,
  required String areaName,
  required String assignmentId,
  String serviceType = 'cleaning',
}) => LocationScopeLeaf(
  organizationId: organizationId,
  organizationNameEn: organizationName,
  zoneId: zoneId,
  zoneNameEn: zoneName,
  siteId: siteId,
  siteNameEn: siteName,
  buildingId: buildingId,
  buildingCode: buildingName,
  buildingNameEn: buildingName,
  floorId: floorId,
  floorCode: floorName,
  floorNameEn: floorName,
  areaId: areaId,
  areaCode: areaName,
  areaNameEn: areaName,
  assignmentId: assignmentId,
  checklistNameEn: 'Checklist $assignmentId',
  serviceTypeCode: serviceType,
  serviceTypeNameEn: serviceType == 'cleaning' ? 'Cleaning' : 'Maintenance',
  serviceTypeNameAr: serviceType == 'cleaning' ? 'النظافة' : 'الصيانة',
);

void main() {
  group('permission-aware location filters', () {
    test(
      'hides singleton hierarchy levels instead of reserving empty space',
      () {
        final scope = LocationFilterScope([
          leaf(
            organizationId: 'org',
            organizationName: 'Organization',
            zoneId: 'zone',
            zoneName: 'West Bay',
            siteId: 'site',
            siteName: 'HQ',
            buildingId: 'b1',
            buildingName: 'Building 1',
            floorId: 'gf',
            floorName: 'Ground Floor',
            areaId: 'a1',
            areaName: 'Washrooms',
            assignmentId: 'c1',
          ),
        ]);

        const selection = LocationFilterSelection();

        for (final dimension in LocationFilterScope.hierarchyDimensions) {
          expect(scope.shouldShow(dimension, selection), isFalse);
        }
        expect(
          scope.shouldShow(LocationFilterDimension.checklistType, selection),
          isTrue,
        );
      },
    );

    test(
      'shows the first hierarchy level where the user has a real choice',
      () {
        final scope = LocationFilterScope([
          leaf(
            organizationId: 'org',
            organizationName: 'Organization',
            zoneId: 'zone',
            zoneName: 'West Bay',
            siteId: 'site',
            siteName: 'HQ',
            buildingId: 'b1',
            buildingName: 'Building 1',
            floorId: 'gf',
            floorName: 'Ground Floor',
            areaId: 'a1',
            areaName: 'Washrooms',
            assignmentId: 'c1',
          ),
          leaf(
            organizationId: 'org',
            organizationName: 'Organization',
            zoneId: 'zone',
            zoneName: 'West Bay',
            siteId: 'site',
            siteName: 'HQ',
            buildingId: 'b2',
            buildingName: 'Building 2',
            floorId: 'gf2',
            floorName: 'Ground Floor',
            areaId: 'a2',
            areaName: 'Pantry',
            assignmentId: 'c2',
          ),
        ]);

        final normalized = scope.normalize(const LocationFilterSelection());

        expect(normalized.organizationId, 'org');
        expect(normalized.zoneId, 'zone');
        expect(normalized.siteId, 'site');
        expect(normalized.buildingId, isNull);
        expect(
          scope.shouldShow(LocationFilterDimension.organization, normalized),
          isFalse,
        );
        expect(
          scope.shouldShow(LocationFilterDimension.zone, normalized),
          isFalse,
        );
        expect(
          scope.shouldShow(LocationFilterDimension.site, normalized),
          isFalse,
        );
        expect(
          scope.shouldShow(LocationFilterDimension.building, normalized),
          isTrue,
        );
      },
    );

    test('shows organization filter only for multi-organization access', () {
      final scope = LocationFilterScope([
        leaf(
          organizationId: 'org1',
          organizationName: 'Org 1',
          siteId: 's1',
          siteName: 'Site 1',
          buildingId: 'b1',
          buildingName: 'B1',
          floorId: 'f1',
          floorName: 'GF',
          areaId: 'a1',
          areaName: 'Area 1',
          assignmentId: 'c1',
        ),
        leaf(
          organizationId: 'org2',
          organizationName: 'Org 2',
          siteId: 's2',
          siteName: 'Site 2',
          buildingId: 'b2',
          buildingName: 'B2',
          floorId: 'f2',
          floorName: 'GF',
          areaId: 'a2',
          areaName: 'Area 2',
          assignmentId: 'c2',
        ),
      ]);

      expect(
        scope.shouldShow(
          LocationFilterDimension.organization,
          const LocationFilterSelection(),
        ),
        isTrue,
      );
    });

    test('checklist type stays available as the fixed operational filter', () {
      final scope = LocationFilterScope([
        leaf(
          organizationId: 'org',
          organizationName: 'Organization',
          siteId: 'site',
          siteName: 'HQ',
          buildingId: 'b1',
          buildingName: 'B1',
          floorId: 'f1',
          floorName: 'GF',
          areaId: 'a1',
          areaName: 'Area',
          assignmentId: 'c1',
          serviceType: 'cleaning',
        ),
        leaf(
          organizationId: 'org',
          organizationName: 'Organization',
          siteId: 'site',
          siteName: 'HQ',
          buildingId: 'b1',
          buildingName: 'B1',
          floorId: 'f1',
          floorName: 'GF',
          areaId: 'a1',
          areaName: 'Area',
          assignmentId: 'c2',
          serviceType: 'maintenance',
        ),
      ]);

      final options = scope.optionsFor(
        LocationFilterDimension.checklistType,
        scope.normalize(const LocationFilterSelection()),
      );

      expect(options.map((option) => option.value), {
        'cleaning',
        'maintenance',
      });
      expect(
        scope.shouldShow(
          LocationFilterDimension.checklistType,
          const LocationFilterSelection(),
        ),
        isTrue,
      );
    });
  });
}
