import 'dart:io';

import 'package:checklist_shared/checklist_shared.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('self-service profile and organization flags are server-driven', () {
    final profile = Profile.fromJson({
      'id': '00000000-0000-4000-8000-000000000111',
      'full_name': 'Company owner',
      'email': 'owner@example.com',
      'role': 'viewer',
      'is_active': false,
      'approval_status': 'pending',
      'self_service_company_signup': true,
    });
    final organization = Organization.fromJson({
      'id': '00000000-0000-4000-8000-000000000222',
      'name_en': 'Example Company',
      'name_ar': 'شركة مثال',
      'self_service': true,
      'country_code': 'QA',
      'default_language': 'ar',
      'setup_completed': true,
    });

    expect(profile.selfServiceCompanySignup, isTrue);
    expect(profile.canUseAdminApp, isFalse);
    expect(organization.selfService, isTrue);
    expect(organization.countryCode, 'QA');
    expect(organization.defaultLanguage, 'ar');
    expect(organization.setupCompleted, isTrue);
  });

  test('inactive pre-purchase subscription is a valid entitlement state', () {
    final entitlement = SubscriptionEntitlement.fromJson({
      'organization_id': '00000000-0000-4000-8000-000000000222',
      'plan_tier': 'starter',
      'product_id': null,
      'subscription_state': 'inactive',
      'expires_at': null,
      'auto_renewing': false,
    });

    expect(entitlement.productId, isEmpty);
    expect(entitlement.isActive, isFalse);
  });

  test('CheckAdmin navigation is Configure-only and has no Reviews tab', () {
    final source = File('lib/main.dart').readAsStringSync();

    expect(source, contains("labelEn: 'Structure'"));
    expect(source, contains("labelEn: 'Checklists'"));
    expect(source, contains("labelEn: 'Users'"));
    expect(source, contains("labelEn: 'Organization'"));
    expect(source, isNot(contains("labelEn: 'Reviews'")));
    expect(source, isNot(contains("screens/reviews_tab.dart")));
  });

  test(
    'company owner registration and verified subscription gate are wired',
    () {
      final source = File('lib/main.dart').readAsStringSync();

      expect(
        source,
        contains("registrationRequestedRole: 'company_owner_request'"),
      );
      expect(source, contains('allowSelfRegistration: true'));
      expect(source, contains('CompanyOnboardingScreen'));
      expect(source, contains('SubscriptionManagementScreen'));
      expect(source, contains('FirstCompanySetupScreen'));
      expect(source, contains('entitlement?.isActive == true'));
    },
  );

  test(
    'phase 3 migration restricts self-service bootstrap to marked account',
    () {
      final migration = File(
        '../../supabase/migrations/20261006090000_phase3_self_service_company.sql',
      ).readAsStringSync();

      expect(migration, contains('self_service_company_signup'));
      expect(migration, contains('company_owner_request'));
      expect(migration, contains('create_self_service_company'));
      expect(migration, contains('complete_initial_company_setup'));
      expect(migration, contains('public.is_org_super_admin'));
      expect(
        migration,
        contains('revoke all on function public.create_self_service_company'),
      );
    },
  );
}
