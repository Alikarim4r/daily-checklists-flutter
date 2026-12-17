# أدلة الاختبار (2026-12-16)

كل الأوامر شُغلت محليًا لأن GitHub Actions متوقفة. لا اختبار لمس قاعدة بيانات حية.

## Daily Checklists، الفرع `handover/consolidation-20261216`

على الماك، worktree من `efd1205`، بالأمر `scripts/check_quality.sh`:

| الجزء | التنسيق | analyze | الاختبارات |
|---|---|---|---|
| `packages/checklist_shared` | ناجح (بعد تنسيق 3 ملفات اختبار في `efd1205`) | No issues found | 117 ناجح |
| `apps/checklist_entry` (CheckIn) | ناجح | No issues found | 16 ناجح |
| `apps/checklist_viewer` (CheckView) | ناجح | No issues found | 35 ناجح |
| `apps/checklist_admin` (CheckAdmin) | ناجح | No issues found | 17 ناجح |

المجموع: 185 اختبار Flutter ناجح، صفر فشل.

في السحابة، على `88ea52f`:
- `python3 scripts/check_sql_migrations.py` بـ `pglast==8.4`: "Parsed 80 migrations; security invariants are present."
- `scripts/test_migrations_postgres.sh` على PostgreSQL 16.15 نظيف: 78 هجرة طُبقت، 2 تخطيتا (`http` و`pg_cron`)، ونجح `workflow_smoke.sql`: "PostgreSQL migration integration test passed."
- `python3 scripts/check_web_portal.py`: "Validated 6 portal pages and signed-download guards."
- `node --check web_portal/portal.js`: ناجح.

إصلاح أثناء الاستلام: كان اختبار الهجرات يتوقف عند الهجرة 77 من 80 لأن `pg_cron` غير موجود في PostgreSQL العادي. `88ea52f` يحمله إن وُجد ويتخطى تلك الهجرة وحدها إن لم يوجد، كما يفعل السكربت مع `http`.

## Smart Meters، الفرع `handover/consolidation-20261216` (`264d801`)

على الماك، worktree، بالأوامر من `docs/RUN_COMMANDS.md` (`flutter analyze` ثم `flutter test` في كل حزمة):

| الجزء | analyze | الاختبارات |
|---|---|---|
| `packages/smart_meters_core` | No issues found | 450 ناجح |
| `apps/dashboard_app` | No issues found | 80 ناجح |
| `apps/admin_app` | No issues found | 34 ناجح |
| `apps/entry_app` | No issues found | 20 ناجح |

المجموع: 584 اختبار Flutter ناجح، صفر فشل.

في السحابة:
- `python3 scripts/check_zero_state_release.py`: `ZERO_STATE_RELEASE=PASS`, `VERSION=1.0.0+11`, `OPERATIONAL_SEEDS=0`, `DEMO_RELEASE_REFERENCES=0`.
- `pytest scripts/tests/test_contabo_migration_manifest.py`: 24 ناجح.

## أمن

- `gitleaks` على لقطتي العمل غير المحفوظ قبل الدفع: بلا نتائج.
- فحص البريد والهواتف: لم يظهر إلا عناوين دعم واختبار.

## لم يُختبر بعد

- بناء الويب وAndroid وiOS للتطبيقات.
- فحص بصري لأي شاشة.
- اختبار انقطاع الشبكة في CheckIn.
- العزل بين المؤسسات على قاعدة حقيقية (يعتمد على P0-2).

## 16 ديسمبر: بناء الويب الكامل ومطابقة الإنتاج

- `scripts/build_web_portal.sh` على الماك عند `bac839f`: انتهى بنجاح (rc=0).
- المخرجات: entry `main.dart.e2c305390540.js`، viewer `main.dart.8ec602186e27.js`، admin `main.dart.075659e25dfd.js`.
- لا يوجد في أي من ملفات `flutter_bootstrap.js` الثلاثة تسجيل لـ service worker، وملفات `flutter_service_worker.js` الثلاثة لا تحتوي `navigate`.
- `scripts/check_web_portal.py` صار يفشل إذا عاد تسجيل الـ service worker أو إذا احتوى الـ worker على `navigate`. جُرّب الاتجاهان: فشل عند حذف bootstrap العارض، وفشل عند حقن `navigate`، ونجح على النسخة المحفوظة.
- CheckIn: `main.dart.js` المبني من المرجع مطابق بايتًا ببايت للمنشور (sha256 يبدأ `e2c3053905408a62`، 4,642,490 بايت). P0-3 حُل.
- CheckView وCheckAdmin: المنشور (9 نوفمبر) يختلف عن بناء المرجع. يحتوي نصوص التصنيفات الجديدة (`Facilities Management`، `floor_number:-1`)، فهو قريب من المرجع لكنه ليس هو. سُجّل P0-7.

## 17 ديسمبر: التصنيف المعتمد والري (فرع `handover/phase3-20261217`)

- السحابة: `check_sql_migrations.py` حلل 81 ترحيلًا والثوابت الأمنية موجودة.
- السحابة: `test_migrations_postgres.sh` (مستخدم pgtest، PostgreSQL 16) طبّق الترحيلات حتى `20261217090000_approved_taxonomy_irrigation.sql` ثم نجح `workflow_smoke.sql` والاختبار الجديد `approved_taxonomy.sql`.
- الاختبار الجديد يتحقق من: وجود صنف الري والمسميات المعتمدة لمؤسسة جديدة؛ وضع القوائم الجديدة حسب تصنيفها (ري، بانتري، طعام، نظافة صحية، تنظيف، صيانة)؛ نقل التصنيف الافتراضي الذي لم يعدّله أحد؛ وعدم المساس بتصنيف عدّله شخص.
- الماك: `flutter test` نجح في shared 117 وviewer 35 وadmin 17 وentry 16، و`flutter analyze` بلا مشكلات.
- لم يُطبق شيء على قاعدة الإنتاج.

## 17 ديسمبر: PDF موحد وتأكيد حفظ الصور (فرع `handover/phase3-20261217`)

- الماك عند `667947d`: shared 118 (أضيف `combined_pdf_test.dart`)، viewer 35، `dart format` بلا تغييرات، `flutter analyze` بلا مشكلات.
- الماك عند `eae08eb` ثم `86e7642` (تنسيق فقط): shared 124 (أضيف `verified_photo_save_test.dart`)، viewer 35، admin 17، entry 16، `flutter analyze` بلا مشكلات.
- لم يُجرب أي منهما على بيانات حقيقية أو على متصفح؛ يحتاج تجربة بعد النشر التجريبي.

## 2026-12-17: CheckAdmin تحديد الكل والتثبيت (فرع `handover/phase3-20261217`)

- commit `a5418f7` ثم تنسيق `a19d543` من الماك.
- على الماك داخل `apps/checklist_admin`: `flutter analyze` بلا مشاكل، و`flutter test` نجح 21 اختبارًا (منها 4 جديدة في `workbench_pin_select_test.dart`: ترتيب المثبت أولًا، وعدم تغيير الترتيب بلا تثبيت، وعدم إضافة صف لقائمة مثبتة مخفية، وأن الإجراء الجماعي لا يمس إلا المحدد الظاهر).
- `dart format --set-exit-if-changed apps/checklist_admin`: لا تغييرات.
- لم يُجرَّب على متصفح أو بيانات حقيقية بعد، ولم يُنشر.

## 2026-12-17: صندوق CheckIn الصادر عند انقطاع الشبكة

- commit `fae770c`، ملف `packages/checklist_shared/test/offline_inspection_outbox_durability_test.dart`، 4 اختبارات على الصندوق المشفر الحقيقي (Hive مع مفتاح AES):
  - فشل المزامنة يترك الفحص وبايتات الصورة كما هي، ويُحسب كفاشل.
  - إغلاق التطبيق وفتحه (إغلاق Hive ثم init) لا يفقد الفحص ولا الصورة ولا وقت الإدخال الأصلي.
  - الحفظ مجددًا بلا شبكة يبقي ترتيب الطابور ويعيد الحالة إلى pending.
  - العنصر لا يخرج إلا باستدعاء remove بعد نجاح.
- على الماك: الملف وحده 4 ناجحة؛ `checklist_shared` كاملًا 128 ناجحة؛ analyze وformat نظيفان.
- لم يُجرَّب قطع الشبكة على هاتف حقيقي.

## 2026-12-17: دمج `main` في فرع منفصل (`handover/main-merge-20261217`، الطلب 17)

- 22 تعارضًا محلولًا، وتفاصيل كل ملف في وصف الطلب 17.
- `python3 scripts/check_sql_migrations.py`: 86 هجرة، الثوابت موجودة.
- اختبار PostgreSQL التكاملي مع `supabase/tests/main_hotfixes_regression.sql`: ناجح، محليًا وعلى GitHub.
- الماك، Flutter 3.44.2: `flutter analyze` بلا ملاحظات في الحزم الأربع؛ الاختبارات: shared 139، entry 16، viewer 35، admin 21، كلها ناجحة؛ التنسيق نظيف.
- GitHub عند `89be7e1`: flutter-quality ناجح للحزم الأربع؛ format-and-sql فشل في فحص البوابة (إصدارات غير موحدة، ورقم هاتف وروابط تذييل ناقصة في `delete-account.html` القادمة من `main`). أُصلح في `f8ef88c`: الإصدار 1.5.7+31 للتطبيقات الثلاثة، وتحديث قيم cache-bust، وحذف رقم الهاتف وإضافة رابط حذف الحساب. `check_web_portal.py` و`node --check` و`test_admin_create_user.mjs` (8/8) ناجحة محليًا.

## 2026-12-17 مساءً: فحص كامل لفرع الدمج (`98b65a1`)

- على الماك، Flutter 3.44.2: `flutter analyze` نظيف في الحزمة المشتركة وCheckIn وCheckView وCheckAdmin.
- `flutter test`: المشتركة 142، CheckIn 16، CheckView 35، CheckAdmin 21، كلها ناجحة.
- اختبار جديد `status_colour_contract_test.dart` يثبت ألوان الإجابات المعتمدة (المثالية زرقاء، العكس أحمر، N/A أسود)، بما فيها البنود التي إجابتها المثالية No.

## 2026-12-17: نشر CheckView وCheckAdmin من `bac839f` والفحص الحي

- البناء على الماك بإعدادات الإنتاج أعطى CheckIn بنفس بصمة المنشور (`e2c3053905408a62`)، وviewer `8ec602186e27` وadmin `075659e25dfd` كما في البناء المرجعي السابق.
- بعد النشر، من الماك: `/` و`/entry/` و`/viewer/` و`/admin/` وملفات `main.dart` المبصّمة كلها 200. `flutter_bootstrap.js` يشير إلى الملف المبصّم، والـ worker المنشور يلغي تسجيل نفسه فقط ولا يعيد تحميل التبويبات. SafeRim وSmart Meters 200.
- لم يُجرب الدخول بحساب حقيقي.


## 2026-12-17: قبول نشر الويب وبناء ملفات AAB الموقعة

- الويب: ملف `main.dart` المنشور لكل من CheckIn وCheckView وCheckAdmin يحمل عنوان مشروع Supabase الإنتاج، وواجهتا REST وAuth في الإنتاج تردّان 401 دون مفتاح (تعملان ومحميتان). حفظ تعديل فعلي لم يُختبر لأنه يحتاج حسابًا حقيقيًا.
- التوقيع: المفاتيح الثلاثة في `~/.smart-meters-signing/` أسماؤها المستعارة `smartmeters-*-upload` ومالكها Smart Meters، وهي نفسها التي وقّعت ملفات AAB لتطبيقات `com.smartmeters.*`، فلم تُستخدم لـ Daily Checklists. مفتاح Daily Checklists (`daily-checklists-release`، بصمة `C4:3D:35:DC:…:F3:6F`) هو الذي وقّع كل ملفات AAB السابقة للمعرّفات الثلاثة منذ 2 أكتوبر.
- البناء من `c70771d` (فرع `handover/main-merge-20261217`) عبر `scripts/build_android_release.sh` بإعدادات الإنتاج، دون مفاتيح جديدة ودون تغيير المعرّفات:

| التطبيق | المعرّف | الإصدار | targetSdk | توقيع AAB (jarsigner) | توقيع APK v2 |
| --- | --- | --- | --- | --- | --- |
| CheckIn | `com.alielhassan.checkin` | 1.5.7 (31) | 36 | verified، `C4:3D:35:DC` | `c43d35dc` |
| CheckView | `com.alielhassan.checkview` | 1.5.7 (31) | 36 | verified، `C4:3D:35:DC` | `c43d35dc` |
| CheckAdmin | `com.alielhassan.checkadmin` | 1.5.7 (31) | 36 | verified، `C4:3D:35:DC` | `c43d35dc` |

- الملفات محفوظة على الماك في `~/daily-checklists-flutter/dist/release-1.5.7-31/` (مستبعدة من Git) مع ملفات الرموز لفك التشويش.
- لم يُتحقق بعد: مطابقة شهادة الرفع في صفحة App integrity في Play Console (تحتاج دخول Ali)، وترحيلات قاعدة الإنتاج التي يعتمد عليها هذا الإصدار (P0-2).

## 2026-12-17: مراجعة A1 وE1 البصرية وإعادة بناء CheckAdmin

- الطريقة: اختبارات Flutter على الماك ترسم الشاشات الحقيقية ببيانات تجريبية عربية، فاتح وداكن، بعرض 390 و1280، بخطوط Noto الموجودة في `packages/checklist_shared`. اللقطات لم تُضف إلى المستودع.
- CheckIn: شاشات المناطق والمواقع والموقع، 12 لقطة، كلها دون أخطاء رسم.
- CheckAdmin: شاشة القوائم المطابقة كانت تتجاوز الشاشة على عرض 390 (22 بكسل يمينًا و14 أسفل). أُصلح في `d1d8665` و`3ed4db5`، وأعيدت اللقطات دون أي تجاوز.
- بعد الإصلاح: `flutter analyze` على `lib` واختبارات CheckAdmin بلا ملاحظات، و21 اختبارًا ناجحًا.
- أعيد بناء CheckAdmin 1.5.7 (31) من `3ed4db5`: jarsigner `jar verified` بالبصمة `C4:3D:35:DC…F3:6F`، وapksigner v2 `c43d35dc…af36f`، والمعرّف `com.alielhassan.checkadmin`، وtargetSdk 36. الملفات السابقة نُقلت إلى `superseded-c70771d/` بجانبها، و`SHA256SUMS.txt` محدث. CheckIn وCheckView لم يتغير كودهما فبقيا كما هما.
