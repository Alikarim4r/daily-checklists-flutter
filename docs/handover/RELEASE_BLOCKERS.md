# عوائق الإصدار

P0 = يمنع الإصدار. P1 = يعتمد على طرف خارجي أو على Ali. P2 = اختياري ولا يؤخر أي إصدار.

## P0

| # | المنتج | العائق | ما يلزم | من |
|---|---|---|---|---|
| P0-1 | Smart Meters | مشروع Supabase الإنتاجي `iqcxgtpcfhoapnklxdyl` لا يُحل في DNS؛ `meters.alielhassan.com` بلا خادم خلفي يعمل، والبيانات غير متحقق منها | فتح لوحة Supabase: هل المشروع موقوف (يُستأنف) أم محذوف؟ وهل توجد نسخة احتياطية؟ | Ali |
| P0-2 | Daily Checklists | غير معروف أي الهجرات الـ 80 مطبقة على الإنتاج `xhdpyiklhouqwrtdwztn` | وصول قراءة لـ Supabase (CLI أو لوحة) لتشغيل `migration list` و`db push --dry-run` | Ali يمنح الوصول |
| P0-3 | Daily Checklists | بناء CheckIn المنشور في 3 ديسمبر لا يطابق أي مصدر محفوظ (service worker يلغي نفسه وتغيير `incremental-checklist-previews`) | إعادة بناء CheckIn من المرجع ومقارنته، ثم إضافة الـ service worker الملغي لنفسه إلى المصدر | Claude (المرحلة 2) |
| P0-4 | المنتجان | المتطلبات المعتمدة غير مكتملة: Select All وPin/Unpin في CheckAdmin، حذف الصور في CheckView، PDF لكل القوائم، فلتر "غرف فنية" | تنفيذ وتحقق بصري | Claude (المرحلة 3) |
| ~~P0-5~~ | المنتجان | ~~أحدث كود موجود على الماك فقط~~ | **حُل:** حُفظ ودُفع إلى فروع `handover/*` | — |

## P1

| # | العائق | من |
|---|---|---|
| P1-1 | GitHub Actions متوقفة منذ 16 ديسمبر بسبب الفوترة؛ الاختبارات تُشغل محليًا حاليًا | Ali |
| P1-2 | الوصول إلى Google Play Console وApp Store Connect ومفاتيح التوقيع | Ali |
| P1-3 | قرار ترحيل البيانات من Supabase Cloud إلى Contabo: هل ومتى | Ali |
| P1-4 | المستودعان الرئيسيان عامّان؛ يُنصح بجعلهما خاصّين | Ali |

## P2

| # | البند |
|---|---|
| P2-1 | ملفات `._*` من macOS في مجلد الإنتاج `site/entry` |
| P2-2 | worktrees قديمة في `/private/tmp` على الماك وفروع `agyiso-lane/*` |
| P2-3 | Smart Meters غير منسق بـ `dart format` (233 ملفًا ستتغير)؛ المستودع لا يفرض التنسيق |
| P2-4 | تحديث الحزم المتأخرة (`flutter pub outdated`) |
