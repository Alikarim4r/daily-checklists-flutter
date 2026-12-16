import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter_test/flutter_test.dart';

UserSiteAccess access({
  DateTime? validFrom,
  DateTime? validUntil,
  bool canRead = true,
  bool canWrite = true,
}) => UserSiteAccess(
  id: 'grant',
  userId: 'user',
  siteId: 'site',
  role: UserRole.technician,
  canRead: canRead,
  canWrite: canWrite,
  canManage: false,
  validFrom: validFrom,
  validUntil: validUntil,
);

void main() {
  group('time-limited site access', () {
    final now = DateTime.utc(2026, 10, 6, 12);

    test('active grant allows its requested permission', () {
      final grant = access(
        validFrom: now.subtract(const Duration(hours: 1)),
        validUntil: now.add(const Duration(hours: 1)),
      );

      expect(grant.allows(SiteAccessRequirement.read, at: now), isTrue);
      expect(grant.allows(SiteAccessRequirement.write, at: now), isTrue);
    });

    test('expired grant fails closed', () {
      final grant = access(
        validUntil: now.subtract(const Duration(seconds: 1)),
      );

      expect(grant.allows(SiteAccessRequirement.read, at: now), isFalse);
      expect(grant.allows(SiteAccessRequirement.write, at: now), isFalse);
      expect(grant.allows(SiteAccessRequirement.none, at: now), isFalse);
    });

    test('future grant is not active early', () {
      final grant = access(validFrom: now.add(const Duration(minutes: 1)));

      expect(grant.allows(SiteAccessRequirement.read, at: now), isFalse);
    });

    test('permission flag is still enforced inside a valid window', () {
      final grant = access(
        validUntil: now.add(const Duration(hours: 1)),
        canWrite: false,
      );

      expect(grant.allows(SiteAccessRequirement.read, at: now), isTrue);
      expect(grant.allows(SiteAccessRequirement.write, at: now), isFalse);
    });
  });
}
