# جرد مصادر الكود (2026-12-16)

## الماك

| المسار | الفرع | الحالة | الحكم |
|---|---|---|---|
| `~/daily-checklists-flutter` | `feat/play-billing-storage` عند `d5e8a7c` | 8 commits غير مدفوعة؛ 93 ملفًا معدّلًا، 3 محذوفة، 74 جديدة | **أحدث نسخة** |
| `~/Downloads/daily-checklists-flutter` | `feature/subscriptions-v1` عند `801091c` | نظيفة | قديمة، للأرشيف فقط |
| `~/smart-meters-platform` | `feature/subscriptions-v1` عند `9379c96` | 147 ملفًا معدّلًا، 21 جديدًا، stash واحد، commit محلي `d4156f2` على `release/zero-state-v1-local` | **أحدث نسخة** |
| `/private/tmp/*` | worktrees قديمة | قابلة للتنظيف | P2 |

ملاحظات:
- الملفات الثلاثة المحذوفة هي `MainActivity.kt` القديمة تحت `com/moehe`، واستُبدلت بأخرى تحت `com/alielhassan`.
- فروع `agyiso-lane/*` في Smart Meters (أكتوبر 1-2) وفرع `gh-pages` المحلي في Daily Checklists (commitان غير موجودين على GitHub) محفوظة داخل ملفات bundle فقط.

## نسخ احتياطية أُخذت (على الماك)

`~/Handover-Backups/20261216/` (نحو 870 MB):
- `daily-checklists-flutter-all-refs.bundle` و`smart-meters-platform-all-refs.bundle`: كل الفروع والوسوم المحلية.
- `dcf-tracked-wip.patch` و`dcf-untracked.tgz` و`smp-tracked-wip.patch` و`smp-untracked.tgz`: العمل غير المحفوظ.
- `smp-stash0.patch`: محتوى stash في Smart Meters.

## GitHub (`Alikarim4r`)

| المستودع | main | ملاحظات |
|---|---|---|
| `daily-checklists-flutter` (عام) | `fee8cad` (10 أكتوبر، PR #14) | وسوم v1.3.0 إلى v1.3.4؛ PR #11 مفتوح |
| `smart-meters-platform` (عام) | `4610d11` (2 أكتوبر) | تاريخ خطي حتى `release/zero-state-v1` (`545b83d`)؛ PR #2 وPR #3 مفتوحان |
| `moehe-hq-meter-readings`, `meeters-html` | — | نماذج HTML أولية من 2025، ليست جزءًا من المنتج |
| `METERS` | — | تصميم غير ذي صلة (Khalij Crypto Market)، ليس جزءًا من المنتج |

فروع الاستلام المدفوعة (بلا force push):
- `daily-checklists-flutter`: `handover/mac-wip-20261216` (`9cd8c14`) و`handover/consolidation-20261216`.
- `smart-meters-platform`: `handover/mac-wip-20261216` (`b650984`)، `handover/zero-state-v1-local-20261006` (`d4156f2`)، `handover/consolidation-20261216` (`264d801`).

قبل الدفع: gitleaks على اللقطتين خرج بلا نتائج، وفحص البريد والهواتف لم يجد إلا عناوين دعم واختبار.

## ويندوز

لا نسخة كود ولا git. يوجد:
- `Desktop\MOEHE-HQ`: ملفات تشغيل وصيانة المبنى.
- `Desktop\Water Meter Readings`: صور قراءات العدادات من واتساب، آخر مجلد بتاريخ 2026-12-09. قد تكون مصدرًا ميدانيًا لاستعادة بيانات Smart Meters.

## خادم Contabo (قراءة فقط)

- `/opt/daily-checklists-staging/site`: البناء المنشور لـ Daily Checklists، مع نسخ احتياطية من 3 ديسمبر.
- `/opt/meters-web-staging/site`: البناء المنشور لـ Smart Meters.
- `/opt/daily-checklists-private-sb` و`/opt/meters-private-sb`: حزم Supabase ذاتية الاستضافة، فارغة.
- `/opt/contabo-migration-artifacts/daily-checklists-tracked-e95f66cdba32-*`: حزمة تحضير ترحيل.
- لا ملفات `.dart` أو `.patch` معدّلة منذ 25 نوفمبر خارج SafeRim.

## فجوة معروفة

بناء CheckIn المنشور في 3 ديسمبر (`release 20261203T142046Z`، تغيير `incremental-checklist-previews`) لم يُعثر على مصدره المطابق تمامًا. إصلاح عدم تسجيل service worker موجود في المصدر (`apps/checklist_entry/web/flutter_bootstrap.js`)، لكن ملف service worker الذي يلغي نفسه وتغيير المعاينات التدريجية غير موجودين في المصدر. انظر `RELEASE_BLOCKERS.md`.

## فجوة معروفة (16 ديسمبر)

- مصدر بناء CheckView وCheckAdmin المنشورين في 9 نوفمبر غير محفوظ في أي فرع أو نسخة وُجدت. أقرب مصدر هو المرجع نفسه، لكن البناء لا يطابقه. الحل المقترح: إعادة النشر من المرجع بعد الموافقة بدل محاولة استرجاع ذلك المصدر.

## فرع غير مدمج على GitHub (17 ديسمبر)

`fix/legacy-viewer-entry-20261010` (آخر commit `3093968`، 10 أكتوبر) فيه 13 commit ليست في المرجع ولا في `main`، و17 ملفًا غير موجودة في المرجع. لم يُعثر على نصوصه المميزة في CheckView أو CheckAdmin أو CheckIn المنشورة، فهو لم يُنشر على هذا الخادم. العمل محفوظ على GitHub ولم يُحذف شيء.

| commit | المحتوى | القرار |
|---|---|---|
| `2aab2c5` | PDF موحد لكل القوائم، وقراءة البنود على دفعات | نُقل إلى `handover/phase3-20261217` (`667947d`) |
| `84efab5` | تأكيد حفظ الصورة في الفحص | نُقل (`eae08eb`) |
| `3093968` | فصل صور المشكلة والإصلاح القديمة | لم يُنقل. يستدعي دالة خادم `detach_checklist_item_photo` غير موجودة في أي هجرة، لا في هذا الفرع ولا في المرجع، فنقله سيعطي خطأ عند الاستخدام. المرجع يغطي صورة الإصلاح بـ `detachFixPhoto` والهجرة `034_controlled_fix_photo_detach.sql`، وCheckView يفصل الصور قبل الإرسال مع بقاء الملف كدليل |
| `eb61151`، `4216616`، `9e4aefb`، `beac774` | تخطيط CheckView القديم (قوائم A4 متراصة، تثبيت، توزيع الفلاتر) | لا يُنقل: CheckView في المرجع أعيد تصميمه ويحقق نفس المتطلبات. التثبيت المطلوب هو في CheckAdmin |
| `d08396f` | عناوين ثابتة لـ 208 قائمة دورات مياه (MOEHE) | خاص بعميل واحد (P2) |
| `66dc623`، `88450b8`، `5766d5d`، `72c2b5a`، `9cd0d8f` | الأساس الذي بُني عليه المرجع لاحقًا (التصنيفات، فلاتر النطاق، PIN) | ملفاتها موجودة في المرجع بنسخ أحدث |
