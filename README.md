# CampusLife

تمرین دوم درس برنامه‌سازی موبایل دانشگاه صنعتی شریف

**دانشجو:** آرمان قنواتی  
**شماره دانشجویی:** `403106498`

## مستندات کامل

توضیحات جزئی‌تر درباره ساختار پروژه، قابلیت‌ها، تصمیم‌های طراحی و راهنمای ارائه توی پوشه [doc](doc/README.md) قرار داره:

- [معرفی و قابلیت‌های برنامه](doc/overview.md)
- [معماری کد و ذخیره‌سازی](doc/architecture.md)
- [تصمیم‌های طراحی و تفاوت‌ها با مستندات](doc/design-decisions.md)
- [راهنمای ارائه روی دستگاه](doc/presentation.md)

## اجرا و ساخت

پروژه با Flutter 3.47 و Dart 3.13 نوشته شده و روی اندروید ۷ به بالا نصب میشه. برای بیلد اندروید به JDK 17، Android SDK 36، NDK، CMake و Ninja نیاز هست.

```sh
flutter pub get
flutter run
flutter analyze
flutter test
flutter build apk --release --split-per-abi
```

فایل‌های APK توی مسیر `build/app/outputs/flutter-apk` ساخته میشن. برای امضا با کلید اختصاصی میشه مسیر فایل keystore و پسوردش رو توی متغیرهای محیطی `CAMPUS_KEYSTORE` و `CAMPUS_KEYSTORE_PASSWORD` گذاشت (با alias برابر با `campuslife`).

## ساخت خودکار APK با GitHub Actions

- گردش‌کار `.github/workflows/ci.yml` روی هر push و pull request به شاخه `main` دستورهای `flutter analyze` و `flutter test` رو اجرا می‌کنه.
- گردش‌کار `.github/workflows/release.yml` با پوش شدن تگ‌هایی با الگوی `v*` (مثل `v1.2.0`) به شکل خودکار تست‌ها رو چک می‌کنه، فایل‌های APK نسخه release (کامل و تفکیک‌شده بر اساس ABI) رو می‌سازه و توی بخش Releases مخزن منتشر می‌کنه.

## خلاصه ساختار کد

- `lib/main.dart`: راه‌اندازی، خوش‌آمدگویی، صفحه قفل با پین ۴ رقمی یا بیومتریک و مسیریابی اصلی بین ۵ تب.
- `lib/ui/`: ویجت‌های مشترک و صفحه‌های اصلی مطابق طرح Figcraft همراه با فرم‌های ساخت و ویرایش و تایمر مطالعه (`study_timer.dart`).
- `lib/data/store.dart`: مدل داده‌ها، محاسبه وضعیت فعالیت‌ها و معدل وزنی، داده‌های نمونه و ذخیره تراکنشی توی SQLite.
- `lib/data/reminders.dart`: زمان‌بندی و به‌روزرسانی اعلان‌های محلی.
- `test/`: تست‌های ویجت و منطق برنامه برای پوشش مسیرهای اصلی و امکانات امتیازی.

## درباره شناسه پکیج

نام پکیج توی صورت تمرین `ir.sharif.mp.403106498` خواسته شده، ولی ابزار `AAPT2` و سیستم عامل اندروید (`PackageParser`) اجازه نمیدن بخش پایانی شناسه با رقم شروع بشه و بیلد با خطا متوقف میشه. به همین دلیل توی APK از `ir.sharif.mp.s403106498` استفاده شده و نام نمایشی برنامه دقیقاً `403106498` هست. جزئیات کاملش رو توی [تصمیم‌های طراحی](doc/design-decisions.md) ببینید.

[مستندات طرح و لوگوی درس](https://github.com/sahrif-mp-ir/14051-HW2)  
[فایل مجوز لوگوی درس](assets/LICENSE.txt)  
[مجوز فونت انگلیسی](assets/OFL-Inter.txt)  
[مجوز فونت فارسی](assets/OFL-NotoNaskhArabic.txt)
