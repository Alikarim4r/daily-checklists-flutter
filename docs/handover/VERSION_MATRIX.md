# مصفوفة الإصدارات وقرار النسخة المرجعية

## Daily Checklists

| التطبيق | المعرّف | الماك (`9cd8c14`) | الويب المنشور (`version.json`) | GitHub main (`fee8cad`) |
|---|---|---|---|---|
| CheckView (`checklist_viewer`) | `com.alielhassan.checkview` | 1.5.6+30 | 1.5.6+30 | أقدم |
| CheckAdmin (`checklist_admin`) | `com.alielhassan.checkadmin` | 1.5.5+29 | 1.5.5+29 | أقدم |
| CheckIn (`checklist_entry`) | `com.alielhassan.checkin` | 1.5.0+18 | 1.5.0+18 | أقدم |
| `checklist_shared` | — | 0.2.0 | — | — |

- عدد الهجرات في المرجع: 80. عدد ملفات الاختبار: 49.
- آخر إصدارات GitHub المنشورة: v1.3.0 إلى v1.3.4 (أغسطس).

**القرار:** المرجع هو عمل الماك كاملًا، محفوظًا في `9cd8c14` ثم `handover/consolidation-20261216`.
الدليل: أرقام الإصدارات تطابق المنشور على الويب، وهو يحتوي كل commits فرع `feat/play-billing-storage` وما بعدها، وmain متأخر عنه.

تحفظ مهم: المرجع لا يحتوي 12 commit من `main` (آخرها `fee8cad` في 10 أكتوبر)، منها الهجرات `035` إلى `038`. نقطة الالتقاء الأخيرة بين الخطين هي `44a8cc0` (14 أغسطس). المرجع النهائي يجب أن يكون دمج الخطين (انظر P0-5 في `RELEASE_BLOCKERS.md`).

استثناء معروف: بناء CheckIn المنشور في 3 ديسمبر يحمل تغييرًا (`incremental-checklist-previews` وservice worker يلغي نفسه) لم يوجد مصدره. يجب إعادة بنائه من المرجع والتحقق قبل أي نشر جديد.

## Smart Meters

| التطبيق | الماك (`264d801`) | الويب المنشور | ما ينتظره `check_zero_state_release.py` |
|---|---|---|---|
| entry_app | 1.0.0+10 في pubspec | 1.0.0+10 | 1.0.0+11 (الفحص نجح) |
| admin_app | 1.0.0+9 | — | — |
| dashboard_app | 1.0.0+5 | — | — |

- عدد الهجرات: 120. عدد ملفات الاختبار: 77. الوسم والإصدار الوحيد على GitHub: `android-1.0.0-10`.

**القرار:** المرجع هو `d4156f2` (فرع `release/zero-state-v1` مع تقوية الخادم وتخزين الشعار) مع عمل الماك غير المحفوظ فوقه، أي `264d801`.
الدليل: التاريخ خطي من main حتى `545b83d`، و`d4156f2` يبني عليه مباشرة، وتطبيق عمل الماك فوقه تم بلا تعارض، واختباراته نجحت.

## فروع للأرشيف فقط (لا تُحذف دون موافقة)

- Daily Checklists: `feature/subscriptions-v1` (PR #11)، `release/google-play-ready-1.3.6`، فروع `feature/global-*` (مدمجة ضمن المرجع)، `feature/unified-checklist-filters-20261014`، `feature/p2-checkin-legacy-final-20261014`.
- Smart Meters: `integration/latest-codex-production` (أغسطس)، فروع `agyiso-lane/*` المحلية، stash `wip-non-conservation-before-pre-conservation-stable`.

## مطابقة بناء الويب مع الإنتاج (16 ديسمبر)

| التطبيق | المنشور | بناء المرجع `bac839f` | النتيجة |
|---|---|---|---|
| CheckIn (entry) | `main.dart.e2c305390540.js` (3 ديسمبر) | `e2c305390540` | مطابق تمامًا |
| CheckView (viewer) | `main.dart.js` sha `b277d2d33e5b` (9 نوفمبر) | `8ec602186e27` | مختلف، المصدر غير معروف |
| CheckAdmin (admin) | `main.dart.js` sha `2174fd92c53d` (9 نوفمبر) | `075659e25dfd` | مختلف، المصدر غير معروف |
