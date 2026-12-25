هر سه مورد انجام شد:
1. **برگشت با کلید `Esc` در کل اپ** (بستن مودال/شیت/دیالوگ/تصویر و ویدیوی تمام‌صفحه، و در `DiaryDetailScreen` ذخیره خودکار + برگشت به خانه، با احترام به `PopScope` در ضبط ویس و جلوگیری از repeat با نگه داشتن کلید).
2. **اسکرول افقی و عمودی با کشیدن موس (Click & Drag)** روی **همه** لیست‌ها (تگ‌ها، مودها، پیشنهاد تگ، تولبار ادیتور، لیست‌ها و ...) با افزودن `PointerDeviceKind.mouse` به `DiaryBouncingScrollBehavior`.
3. **اتصال کامل `silky_scroll: ^2.7.0`** با یک کلاس تنظیمات مشترک (`DiarySilkyScroll`) روی تمام اسکرول‌های اصلی و افقی، تنظیم‌شده روی نرم‌ترین حالت ممکن (`Curves.easeOutQuart` + `decayLogFactor` ملایم + `BouncingScrollPhysics`).

*(روی لیست‌های افقیِ داخل صفحه مثل تگ‌ها و مودها، `mouseWheelVerticalDeltaBehavior` روی `forwardToVerticalAncestorOrSelf` است تا وقتی موس روی تگ رد می‌شود اسکرول عمودی صفحه خراب نشود؛ با **Shift + Wheel** یا **کشیدن موس** افقی می‌رود، و روی تولبار بالا چون والد عمودی ندارد با چرخ معمولی موس هم مستقیم افقی اسکرول می‌شود. اگر خواستی چرخ معمولی موس روی تگ‌ها/مودها هم مستقیم افقی بچرخاند، فقط در `diary_silky_scroll.dart` آن یک مقدار را به `MouseWheelVerticalDeltaBehavior.always` تغییر بده.)*

---

### ۱. `pubspec.yaml` (نسخه کامل)



---

### ۲. فایل جدید: `lib/core/widgets/diary_silky_scroll.dart`



---

### ۳. `lib/main.dart` (نسخه کامل — پشتیبانی `Esc` سراسری + درگ با موس)



---

### ۴. `lib/features/home/home_screen.dart` (نسخه کامل — با `DiarySilkyScroll`)



---

### ۵. `lib/features/diary/diary_detail_screen.dart` (نسخه کامل — با `DiarySilkyScroll` روی لیست اصلی، نوار مودها و پیشنهاد تگ)



---

### ۶. `lib/features/editor/diary_editor_toolbar.dart` (نسخه کامل — تولبار افقی با `DiarySilkyScroll`)



---

### ۷. `lib/features/home/widgets/tag_explorer_sheet.dart` (نسخه کامل — با `DiarySilkyScroll`)



---

### اجرای نهایی
```bash
flutter pub get
flutter run -d linux --release
```
*(اگر با `v1.0.5` می‌خواهی روی گیتهاب هم پابلیش کنی، قبل از تگ خط `version:` در `pubspec.yaml` را بکن `1.0.5+6`.)*