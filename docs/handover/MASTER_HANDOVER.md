# ملف الاستلام الرئيسي: Daily Checklists وSmart Meters

تاريخ الاستلام: 2026-12-16. المالك: Ali. المنفّذ: Claude (ملكية هندسية كاملة).

هذا المجلد هو نقطة البداية لأي جلسة لاحقة. يغطي المنتجين معًا، مع أن لكل منتج مستودعه المستقل:

| المنتج | المستودع | فرع المرجع بعد الاستلام |
|---|---|---|
| Daily Checklists (CheckIn وCheckView وCheckAdmin) | `Alikarim4r/daily-checklists-flutter` | `handover/consolidation-20261216` |
| Smart Meters (Entry وAdmin وDashboard) | `Alikarim4r/smart-meters-platform` | `handover/consolidation-20261216` |

## الحالة بإيجاز

- أحدث كود Daily Checklists كان على الماك فقط: 8 commits غير مدفوعة و170 ملفًا غير محفوظ، منها نحو 30 migration. حُفظ كله ودُفع إلى GitHub في فروع `handover/*`.
- أحدث كود Smart Meters كان على الماك أيضًا: commit محلي `d4156f2` وتعديلات غير محفوظة. حُفظ كله ودُفع.
- اختبارات الفرعين المرجعيين نجحت محليًا (التفاصيل في `TEST_EVIDENCE.md`).
- النسخة الحية من Daily Checklists تعمل على Contabo وتتصل بـ Supabase Cloud الحي.
- النسخة الحية من Smart Meters تشير إلى مشروع Supabase لا يُعثر عليه في DNS. هذا عائق P0 يحتاج Ali (انظر `RELEASE_BLOCKERS.md`).
- CheckIn المنشور يطابق بناء المرجع بايتًا ببايت، فالمرجع هو مصدره (P0-3 حُل).
- CheckView وCheckAdmin المنشوران ما زالا يسجّلان service worker يعيد تحميل التبويبات المفتوحة. الإصلاح في المصدر (`bac839f`) وينتظر موافقة Ali على النشر (P0-7).
- لم يُعدّل أي شيء على الإنتاج، ولم يُدمج شيء في `main`.

## الملفات

| الملف | المحتوى |
|---|---|
| `SOURCE_INVENTORY.md` | كل نسخ الكود التي وُجدت وأين |
| `VERSION_MATRIX.md` | الإصدارات وقرار النسخة المرجعية |
| `ARCHITECTURE.md` | البنية التقنية للمنتجين |
| `APPROVED_REQUIREMENTS.md` | المتطلبات المعتمدة من Ali وحالة كل منها |
| `DATABASE_STATUS.md` | حالة قواعد البيانات والهجرات |
| `DEPLOYMENT_MAP.md` | أين يعمل كل شيء الآن |
| `RELEASE_BLOCKERS.md` | العوائق مصنفة P0 وP1 وP2 |
| `TEST_EVIDENCE.md` | نتائج الاختبارات بالأرقام والأوامر |
| `EXECUTION_PLAN.md` | خطة المراحل 1 إلى 5 |
| `PROGRESS.json` | حالة التنفيذ آليًا |
| `RESUME.md` | كيف تكمل جلسة جديدة من حيث توقفنا |

## قواعد ثابتة

- لا أوامر تدميرية، ولا حذف، ولا force push، ولا استبدال قاعدة بيانات حية دون موافقة Ali الصريحة.
- الإنتاج للقراءة فقط حتى يوافق Ali على نشر نسخة محددة.
- لا أسرار ولا بيانات عملاء في المستودع أو التقارير.
- كل مشكلة تصنف P0 أو P1 أو P2، ولا يؤخر P2 أي إصدار.
- خوادم SafeRim وحاوياتها وبياناتها خارج هذا العمل كليًا.
