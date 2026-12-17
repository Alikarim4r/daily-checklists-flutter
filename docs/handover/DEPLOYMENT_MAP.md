# خريطة النشر الحالية (قراءة فقط، 2026-12-16)

| الخدمة | النطاق | يُخدم من | الخادم الخلفي |
|---|---|---|---|
| بوابة Daily Checklists والتطبيقات الثلاثة على الويب | `inspection.alielhassan.com` | Contabo، خدمة Coolify caddy، المجلد `/opt/daily-checklists-staging/site` | Supabase Cloud `xhdpyiklhouqwrtdwztn` |
| Smart Meters على الويب | `meters.alielhassan.com` | Contabo، خدمة Coolify caddy، المجلد `/opt/meters-web-staging/site` | منذ 17 ديسمبر: Supabase الذاتي على Contabo (`meters-private-sb`) عبر `https://meters.alielhassan.com/sb`، بعد استعادة نسخة 29 يوليو. التفاصيل في `docs/handover/METERS_DATA_RECOVERY.md` بمستودع Smart Meters |

- النطاقان يشيران إلى خادم Contabo نفسه ويردان 200.
- لكل منهما أيضًا عنوان `sslip.io` للتجربة.
- الإصدارات المنشورة: CheckView 1.5.6+30، CheckIn 1.5.0+18، CheckAdmin 1.5.5+29، Smart Meters entry 1.0.0+10.
- آخر نشر لـ CheckIn: 2026-12-03 (`release 20261203T142046Z`)، مع نسختين احتياطيتين في `/opt/daily-checklists-staging/`.
- آخر نشر لـ CheckView وCheckAdmin: 2026-12-17 من المرجع `bac839f` (الإصدار المعروض لم يتغير: 1.5.6+30 و1.5.5+29). الرجوع: فك `site.pre-viewer-admin-20261217.tgz` في مجلد مؤقت ثم نسخ `site/viewer` و`site/admin` منه.
- مجلد `site/entry` يحوي ملفات macOS `._*` زائدة (P2).

## خارج النطاق

- حاويات SafeRim وبياناتها على الخادم نفسه: لا تُلمس.
- حزمتا Supabase الذاتيتان على Contabo جاهزتان لكن فارغتان؛ لا تستقبلان أي حركة.

## المتاجر

- Google Play وApp Store: لم يُتحقق من حالة القوائم أو الإصدارات؛ يحتاج وصولًا من Ali (P1).
- مفاتيح التوقيع: `key.properties` غير موجود في المستودع، وهذا صحيح. مفتاح رفع Daily Checklists على الماك في `~/Library/Application Support/Daily Checklists Signing/android-release.jks` (الاسم المستعار `daily-checklists-release`، المالك AliMind Daily Checklists، بصمة SHA-256 تبدأ `C4:3D:35:DC`)، وكلمتا المرور في Keychain، و`scripts/build_android_release.sh` يقرأهما تلقائيًا. كل ملفات AAB السابقة للمعرّفات `com.alielhassan.checkin/checkview/checkadmin` موقعة بهذا المفتاح. أما المفاتيح الثلاثة في `~/.smart-meters-signing/` فهي لتطبيقات Smart Meters (`com.smartmeters.*`) وليست لـ Daily Checklists. بحث 17 ديسمبر الأول فاته هذا المجلد.
