# بیلد و امضا

## پیش‌نیازهای محیط بیلد

بدون این سه مورد، بیلد اندروید روی این ماشین اجرا نمی‌شود.

### ۱. پروکسی برای JVM

شبکه، درخواست‌های `dl.google.com` را فیلتر می‌کند و به‌جای پاسخ واقعی یک صفحه
«404» جعلی برمی‌گرداند؛ Gradle آن را «Resource missing» گزارش می‌کند. `curl`
متغیر `HTTP_PROXY` را می‌خواند اما JVM نمی‌خواند، بنابراین پروکسی باید صریح به
Gradle داده شود. در `~/.gradle/gradle.properties` (نه در مخزن، چون محلی است):

```properties
systemProp.http.proxyHost=127.0.0.1
systemProp.http.proxyPort=10808
systemProp.https.proxyHost=127.0.0.1
systemProp.https.proxyPort=10808
systemProp.http.nonProxyHosts=localhost|127.0.0.1
systemProp.https.nonProxyHosts=localhost|127.0.0.1
```

پورت را با پورت کلاینت خودت جایگزین کن. آزمون سلامت:

```bash
curl -sS -o /dev/null -w "%{http_code}" https://dl.google.com/dl/android/maven2/androidx/annotation/annotation-jvm/1.8.2/annotation-jvm-1.8.2.pom
```

اگر Gradle یک بسته را «missing» بخواند در حالی که همین آدرس ۲۰۰ می‌دهد، نتیجه
منفیِ کش‌شده باقی مانده است؛ دیمن را متوقف و کش metadata را پاک کن:

```bash
cd apps/mobile/android && ./gradlew --stop
rm -rf ~/.gradle/caches/modules-2/metadata-*
```

### ۲. Android SDK Platform 37

`flutter_secure_storage` نسخه ۱۱ با `compileSdk 37` ساخته می‌شود:

```bash
sdkmanager "platforms;android-37.0"
```

### ۳. سازگاری AGP ۹

`flutter_secure_storage` تا نسخه ۱۰ کلاس‌پث AGP خودش را pin می‌کند و زیر
AGP ۹ باعث `NullPointerException` در پلاگین Gradle فلاتر می‌شود
(`FlutterPluginUtils.getLegacyAndroidExtension`). حداقل نسخه ۱۱ لازم است و
`AndroidOptions` باید `storageNamespace` را به‌جای `sharedPreferencesName`
بگیرد. هر پکیج دیگری که `classpath 'com.android.tools.build:gradle:…'` داشته
باشد همین خطا را می‌سازد.

## امضا
```bash
keytool -genkeypair -v -keystore ravaal.jks -keyalg RSA -keysize 2048 -validity 10000 -alias ravaal
```
- فایل `android/key.properties` یا متغیرهای `RAVAAL_KEYSTORE_*` ست شود؛ بیلد release بدون آن fail می‌کند
- هرگز jks یا key.properties را کامیت نکن

## بیلد انتشار

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols --split-per-abi --target-platform android-arm,android-arm64
```

`--target-platform` اجباری است: انتخاب ABI از `ndk.abiFilters` برداشته شده،
چون AGP وجود هم‌زمان `abiFilters` و splits را رد می‌کند
(`Conflicting configuration ... in ndk abiFilters cannot be present when
splits abi filters are set`). بدون این پرچم، خروجی شامل `x86_64` هم می‌شود.

`--split-debug-info` را نگه دار؛ بدون آن `--obfuscate` نماد‌های لازم برای
خواندن stack trace را دور می‌ریزد. پوشه symbols را کنار هر انتشار بایگانی کن.

خروجی مورد انتظار: `app-armeabi-v7a-release.apk` و `app-arm64-v8a-release.apk`.

```bash
flutter build appbundle --release # فقط پس از تایید پنل مایکت برای AAB
```

## نسخه‌گذاری
- `version: 0.1.0+7` → versionName 0.1.0، versionCode 7 (افزایشی)
- targetSdk 35، minSdk از Flutter (21+)، abiFilters armeabi-v7a + arm64-v8a، shrinkResources فعال

## rollout
10% → 50% → 100% در پنل مایکت؛ نسخه قبلی برای rollback نگه داشته شود
