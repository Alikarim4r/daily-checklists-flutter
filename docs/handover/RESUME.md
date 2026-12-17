# كيف تكمل جلسة جديدة

1. اقرأ `MASTER_HANDOVER.md` ثم `PROGRESS.json` ثم `RELEASE_BLOCKERS.md`.
2. استنسخ المستودعين. Daily Checklists: فرع `handover/main-merge-20261217`. Smart Meters: فرع `handover/consolidation-20261216`. أو فرع جديد من أيهما.
3. شغّل البوابات قبل أي تغيير:
   - Daily Checklists: `python3 -m pip install -r requirements-dev.txt` ثم `./scripts/check_quality.sh`. اختبار PostgreSQL يحتاج مستخدمًا غير root.
   - Smart Meters: `flutter analyze && flutter test` في `packages/smart_meters_core` و`apps/dashboard_app` و`apps/admin_app` و`apps/entry_app`، ثم `python3 scripts/check_zero_state_release.py`.
4. الأجهزة: الماك فيه flutter وصلاحية الدفع إلى GitHub. ويندوز بلا git. خادم Contabo: لا تغيير إلا بموافقة Ali على خطوة بعينها.
5. النسخ الاحتياطية على الماك في `~/Handover-Backups/20261216/`.
6. لا تلمس SafeRim. لا تنشر على الإنتاج ولا تدمج في `main` ولا تحذف شيئًا دون موافقة Ali.
7. حدّث `PROGRESS.json` و`TEST_EVIDENCE.md` بعد كل خطوة مكتملة.
