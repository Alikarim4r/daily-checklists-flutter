# البنية التقنية

## Daily Checklists

- monorepo بـ melos: ثلاثة تطبيقات Flutter (`apps/checklist_entry` وهو CheckIn، و`apps/checklist_viewer` وهو CheckView، و`apps/checklist_admin` وهو CheckAdmin) وحزمة مشتركة `packages/checklist_shared`.
- الحالة: Riverpod 2. الخادم: Supabase (Auth وPostgREST وStorage وRPC). التخزين المحلي: Hive مع `flutter_secure_storage` لتشفير قائمة العمل دون اتصال.
- التقارير: `pdf` و`printing`. التوقيع: `signature`. الصور: `image_picker` مع علامة مائية.
- الاشتراكات: `in_app_purchase` (Google Play)، والتحقق في Edge Functions: `verify-google-play-subscription` و`verify-google-play-library-purchase`. حذف الحساب: `delete-account`.
- الصلاحيات تُفرض في PostgreSQL عبر RLS وRPCs: مؤسسة، منطقة، موقع، مبنى، طابق، منطقة، ونوع خدمة. المالك محدد بـ UUID محمي.
- دورة الفحص: مسودة ثم حفظ ثم إرسال ثم اعتماد أو إرجاع، مع قفل تفاؤلي `version` وسجل تدقيق ومنع تعديل الحالات النهائية.
- مكتبة القوائم العالمية (Library 2.0) وPPM وHSE والوثائق الفنية (P3) أضيفت في أكتوبر.
- بوابة ويب ثابتة في `web_portal/` (الصفحة الرئيسية، الخصوصية، حذف الحساب، التنزيلات).
- CheckIn على الويب لا يسجل service worker الخاص بـ Flutter، لأنه كان يسبب حلقة إعادة تحميل؛ للتطبيق صندوق صادر خاص به للعمل دون اتصال.

## Smart Meters

- monorepo: `apps/entry_app` (إدخال القراءات)، `apps/admin_app` (الإدارة)، `apps/dashboard_app` (اللوحة)، وحزمة `packages/smart_meters_core`.
- Riverpod 2، Supabase، Hive، `fl_chart` للرسوم، `pdf` و`printing` للتقارير، `in_app_purchase` للاشتراكات مع Edge Function `google-play-verify`.
- النموذج: مؤسسات ومواقع ومناطق، عدادات ماء وكهرباء وBTU وفئات قابلة للتهيئة، مجموعات حساب COP، صور قراءات، وطبقة conservation.
- يحل محل نموذج Firebase قديم مجمد (`water-meters-system`) لا يُعدل.

## الفصل بين المنتجين

المستودعان مستقلان تمامًا: لا مشروع Supabase مشترك ولا مفاتيح ولا هجرات مشتركة. هذا مكتوب في README كل منهما ويجب أن يبقى.
