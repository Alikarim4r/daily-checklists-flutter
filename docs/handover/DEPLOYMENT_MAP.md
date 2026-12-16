# خريطة النشر الحالية (قراءة فقط، 2026-12-16)

| الخدمة | النطاق | يُخدم من | الخادم الخلفي |
|---|---|---|---|
| بوابة Daily Checklists والتطبيقات الثلاثة على الويب | `inspection.alielhassan.com` | Contabo، Coolify caddy `portal-dti2xa0a8prl7k9vpbjiqknp`، المجلد `/opt/daily-checklists-staging/site` | Supabase Cloud `xhdpyiklhouqwrtdwztn` |
| Smart Meters على الويب | `meters.alielhassan.com` | Contabo، Coolify caddy `meters-x6svznv9sdsfoxo1jf5nwpia`، المجلد `/opt/meters-web-staging/site` | Supabase Cloud `iqcxgtpcfhoapnklxdyl` (لا يُحل) |

- النطاقان يشيران إلى `185.176.252.224` ويردان 200.
- لكل منهما أيضًا عنوان `sslip.io` للتجربة.
- الإصدارات المنشورة: CheckView 1.5.6+30، CheckIn 1.5.0+18، CheckAdmin 1.5.5+29، Smart Meters entry 1.0.0+10.
- آخر نشر لـ CheckIn: 2026-12-03 (`release 20261203T142046Z`)، مع نسختين احتياطيتين في `/opt/daily-checklists-staging/`.
- مجلد `site/entry` يحوي ملفات macOS `._*` زائدة (P2).

## خارج النطاق

- حاويات SafeRim وبياناتها على الخادم نفسه: لا تُلمس.
- حزمتا Supabase الذاتيتان على Contabo جاهزتان لكن فارغتان؛ لا تستقبلان أي حركة.

## المتاجر

- Google Play وApp Store: لم يُتحقق من حالة القوائم أو الإصدارات؛ يحتاج وصولًا من Ali (P1).
- مفاتيح التوقيع: لم يُتحقق من مكانها؛ `key.properties` غير موجود في المستودع، وهذا صحيح.
