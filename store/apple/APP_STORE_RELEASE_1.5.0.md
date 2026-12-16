# Apple Store Release Package — Daily Checklists

Prepared: 2026-10-06
Version: 1.5.0 (18)
Developer/Support: Support@alielhassan.com
Marketing URL: https://inspection.alielhassan.com/
Privacy URL: https://inspection.alielhassan.com/privacy.html
Account deletion URL: https://inspection.alielhassan.com/account-deletion.html

## Canonical apps

### CheckIn
- Bundle ID: com.alielhassan.checkin
- App name: CheckIn
- Subtitle: Field Inspections & Evidence
- Primary purpose: guided field inspections, findings, photos, signatures, offline-capable submissions.
- Keywords (draft): inspection,checklist,field,facility,maintenance,safety,quality,audit,operations,evidence
- Promotional text: Run structured field inspections, capture evidence, and submit operational checklists from the point of work.
- Description:
  CheckIn is the field inspection app in the Daily Checklists platform. It helps operational teams complete structured checklists, record findings, attach inspection evidence, sign submissions, and keep work moving in environments where reliable field execution matters.

  CheckIn works with the Daily Checklists organization, location, permissions, and checklist structure managed through CheckAdmin, while submitted inspections can be monitored and reviewed through CheckView.

  Key capabilities include guided inspections, photos and evidence, signatures, multilingual workflows, role-based access, and offline-ready field activity where supported by the configured workflow.

### CheckView
- Bundle ID: com.alielhassan.checkview
- App name: CheckView
- Subtitle: Monitor Inspections & Findings
- Primary purpose: monitoring, review, findings/overdue tracking, operational visibility and reports.
- Keywords (draft): inspection,checklist,monitor,facility,quality,operations,report,audit,findings,workflow
- Promotional text: Review inspections, follow findings and overdue items, and keep operational status visible in one place.
- Description:
  CheckView is the monitoring and review app in the Daily Checklists platform. It gives supervisors and managers a focused view of inspection results, findings, evidence, overdue items, approvals, and operational follow-up.

  It is designed for teams that need clear visibility across locations without relying on disconnected spreadsheets, paper records, or scattered messages.

  CheckView works with inspections submitted through CheckIn and the organization, checklist, user, and permission structure managed through CheckAdmin.

### CheckAdmin
- Bundle ID: com.alielhassan.checkadmin
- App name: CheckAdmin
- Subtitle: Checklist & Operations Admin
- Primary purpose: organization setup, locations, checklist library, users, roles, permissions and policies.
- Keywords (draft): checklist,inspection,admin,facility,operations,workflow,quality,safety,sites,management
- Promotional text: Create checklist structures, manage locations and users, and control how inspections operate across your organization.
- Description:
  CheckAdmin is the administration app in the Daily Checklists platform. It is used to create and manage checklist structures, locations, users, permissions, operational policies, and professional checklist-library content.

  CheckAdmin provides the management foundation used by CheckIn for field execution and CheckView for monitoring and review.

  It is intended for authorized organization administrators and operational managers who configure how inspection work is structured and controlled.

## Localization plan
Initial App Store metadata:
- English (primary)
- Arabic

The apps support a broader multilingual operating model; App Store localizations should only be added after each store description is reviewed for language quality.

## App Review readiness checklist
- [ ] Apple Distribution certificate available in the signing keychain.
- [ ] App Store provisioning profiles exist for all three canonical bundle IDs.
- [ ] App records are created in App Store Connect.
- [ ] App Store review demo account/credentials are prepared for each role-gated app.
- [ ] Privacy questionnaire is completed from actual application/data flows.
- [ ] Screenshots are captured from the final iOS 1.5.0 (18) build.
- [ ] Age rating/export compliance questions are completed accurately.
- [ ] Subscription/IAP mapping is reviewed for Apple before enabling paid iOS distribution.
- [ ] IPA archives are exported with App Store signing and validated.
- [ ] Builds are uploaded to App Store Connect and TestFlight validation is clean.

## Important billing note
The current paid-subscription implementation contains Google Play billing work. Do not claim or enable equivalent iOS paid subscription functionality until Apple In-App Purchase / App Store billing requirements are implemented and validated for the iOS distribution. Store submission must accurately reflect the functionality actually available in the submitted iOS build.
