# TERMIUX MAJOR (iOS)

تطبيق Terminal محلي متكامل لنظام iOS (مصمم خصيصًا لـ iPhone 14 Pro Max، متوافق مع iOS 16+) مبني بـ SwiftUI وNetwork.framework وJavaScriptCore وiOS Keychain، مع ربط رسمي بتطبيق Apple Files (`On My iPhone / TERMIUX MAJOR`).

## ما يعمل محليًا فعليًا (بدون أي تزييف)
- **طرفية تفاعلية حقيقية**: تنفيذ أوامر محلية حقيقية (`pwd`, `cd`, `ls`, `mkdir`, `touch`, `cat`, `head`, `tail`, `echo`, `cp`, `mv`, `rm`, `find`, `tree`, `grep`, `wc`, `sort`, `uniq`, `whoami`, `uname`, `date`, `env`, `export`, `history`, `which`, `du`, `df`, `clear`, `neofetch`, `compat`, `pkg`) مع دعم `|`, `>`, `>>`, `TAB`, `CTRL`, التاريخ، وإلغاء التنفيذ.
- **JavaScriptCore (`js`)**: تشغيل كود JavaScript حقيقي محليًا داخل iOS.
- **URLSession (`curl`)**: طلبات HTTP/HTTPS حقيقية (`GET` / `HEAD`).
- **خادم HTTP محلي (`LocalServerManager`)**: عبر `Network.framework` (`NWListener`) أثناء فتح التطبيق في الواجهة الأمامية.
- **تطبيق Files**: مجلد `On My iPhone / TERMIUX MAJOR` عبر `UIFileSharingEnabled` و `LSSupportsOpeningDocumentsInPlace`.
- **تعدد النوافذ + Split View + محرر أكواد + ثيمات ومظهر حي + Keychain Vault**.

## البناء والترجمة عبر Codemagic.io (بدون Mac)
1. أنشئ مستودعًا جديدًا على GitHub وارفع محتويات هذا المجلد كاملة (بحيث يكون `project.yml` و `codemagic.yaml` في الجذر).
2. ادخل إلى [codemagic.io](https://codemagic.io) واربط مستودع GitHub.
3. سيقرأ Codemagic ملف `codemagic.yaml` تلقائيًا ويعرض لك مسارين:
   - **`ios-termiux-unsigned`**: يثبّت `xcodegen`، يولّد `TermiuxMajor.xcodeproj`، يشغّل الاختبارات، ويبني ملف `TERMIUX_MAJOR_unsigned.ipa` (جاهز للتوقيع عبر Sideloadly / AltStore / TrollStore).
   - **`ios-termiux-signed`**: لبناء `.ipa` موقع مباشرة إذا ربطت حساب Apple Developer الخاص بك.
4. اضغط **Start new build** وحمّل ملف `.ipa` من قسم **Artifacts**.

## البناء محليًا على Mac (اختياري)
```bash
brew install xcodegen
xcodegen generate --spec project.yml
open TermiuxMajor.xcodeproj
```
