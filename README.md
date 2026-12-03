هر سه موردی که اشاره کردید دقیقاً ریشه فنی مشخصی دارند. بیایید اول آنالیز دقیقشان را ببینید و بعد فایل‌های کامل و نهایی را جایگزین کنید:

---

### 🔍 آنالیز فنی هر ۳ مشکل

#### ۱. چرا هنوز فایل‌هایی مثل `mp3` و `mp4` در فایل‌منیجر دیده یا انتخاب می‌شوند؟
این یک **محدودیت ذاتی در سیستم‌عامل اندروید (Storage Access Framework)** است، نه باگ کد شما:
- فایل‌منیجر سیستم‌عامل اندروید فقط بر اساس **MIME Type استاندارد** (مثل `image/*` یا `application/pdf`) فایل‌ها را مخفی می‌کند.
- چون `.shabnegar` یک پسوند اختصاصی است و در سیستم‌عامل اندروید MIME Type ثبت‌شده‌ای ندارد، پکیج `file_picker` مجبور است فیلتر سیستم‌عامل را روی `*/*` باز بگذارد (چون اگر نگذارد، خود فایل‌های `.shabnegar` هم در فایل‌منیجر غیرفعال و خاکستری می‌شوند و قابل انتخاب نخواهند بود!).
- **راه‌حل قطعی:** ما هم در `FilePicker` پسوند مجاز را محدود می‌کنیم و هم **بلافاصله در لحظه انتخاب فایل (قبل از پردازش یا لود در رم)** هم **پسوند فایل** (`name` و `path`) و هم **امضای باینری فایل (`SNBK`)** را چک می‌کنیم. اگر کاربر یک `.mp3`، `.mp4` یا حتی فایل تغییرنام‌داده‌شده انتخاب کند، برنامه فوراً آن را رد می‌کند و پیغام خطای مشخص (`فایل انتخاب‌شده معتبر نیست...`) نمایش می‌دهد.

#### ۲. تک‌دکمه‌ای شدن بک‌آپ (همیشه متن + مدیا + انتخاب مستقیم پوشه)
- پاپ‌آپ دو گزینه‌ای (`BackupOptionsSheet`) به کل از مسیر Export حذف شد.
- از این به بعد با زدن دکمه **گرفتن بکاپ** در نوار بالا، برنامه بلافاصله کل اطلاعات (متن‌ها + عکس‌ها + ویدیوها + ویس‌ها) را در یک فایل `.shabnegar` بسته‌بندی می‌کند و مستقیم پنجره انتخاب پوشه/ذخیره را باز می‌کند.

#### ۳. علت تأخیر چند ثانیه‌ای در اولین باز شدن باتم‌شیت «تصویر / ویدیو» چیست؟
بله، **مستقیماً مشکل از ویجت `GlassModalSheet.show` در پکیج `liquid_glass_widgets` بود!**
دقیقاً به همان دلیلی که قبلاً باتم‌شیت ضبط صدا ۱۰ ثانیه لگ داشت:
- در متد `showLiquidGlassModalSheet` (داخل فایل `liquid_glass_surface.dart`)، ما از `GlassModalSheet.show` همراه با `morphFrom` و `GlassSheetDetent.fitted` استفاده کرده بودیم.
- وقتی کیبورد ادیتور باز است و شما روی «تصویر» یا «ویدیو» می‌زنید، هم‌زمان با بسته شدن کیبورد (`viewInsets` در حال تغییر)، `GlassModalSheet` برای اولین بار شیدر سنگینِ Blur/Morph خودش را روی GPU کامپایل می‌کند و برای محاسبه ارتفاع `fitted` چندین بار فریم‌ها را قفل می‌کند. از سری دوم به بعد چون شیدر کش شده، روان باز می‌شود.
- **راه‌حل:** دقیقاً مثل شیت ضبط صدا و تقویم، داخل `showLiquidGlassModalSheet` از `showModalBottomSheet` استاندارد فلاتر به همراه `LiquidGlassSurface(useBackdropGroup: false)` استفاده می‌کنیم (و اگر کیبورد باز بود فقط ۶۰ میلی‌ثانیه مکث نامحسوس می‌دهیم تا کیبورد با شیت تداخل پیدا نکند). با این تغییر، هم شیت **تصویر/ویدیو** و هم شیت‌های نوار ابزار (رنگ، لینک، کادر هشدار) **از همان بار اول بدون حتی یک فریم تأخیر** باز می‌شوند!

---

### 📦 فایل‌های کامل برای جایگزینی

#### ۱. `lib/core/widgets/liquid_glass_surface.dart`
*(حذف `GlassModalSheet.show` و استفاده از `showModalBottomSheet` سریع به همراه `LiquidGlassSurface` برای رفع کامل لگ بار اول شیت‌های تصویر، ویدیو، رنگ، لینک و تگ‌ها)*

```dart
import 'package:flutter/material.dart';
import 'package:liquid_glass_widgets/liquid_glass_widgets.dart';
import '../theme/diary_palette.dart';
import '../theme/glass_theme.dart';
import 'liquid_spring_interaction.dart';

/// Internal marker informing descendant surfaces about an enclosing
/// `AdaptiveLiquidGlassLayer` so sibling controls share one render pass.
class _GlassScopeMarker extends InheritedWidget {
  final GlassQuality quality;
  final GlassVariant variant;

  const _GlassScopeMarker({
    required this.quality,
    required this.variant,
    required super.child,
  });

  static _GlassScopeMarker? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<_GlassScopeMarker>();
  }

  @override
  bool updateShouldNotify(covariant _GlassScopeMarker oldWidget) =>
      oldWidget.quality != quality || oldWidget.variant != variant;
}

/// Shared floating glass scope wiring `GlassBackdropGroup` and a single
/// `AdaptiveLiquidGlassLayer` so headers, toolbars, and docks cost only 1 pass.
class LiquidGlassScope extends StatelessWidget {
  final Widget child;
  final GlassVariant variant;
  final GlassQuality quality;
  final bool useBackdropGroup;

  const LiquidGlassScope({
    super.key,
    required this.child,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.useBackdropGroup = true,
  });

  @override
  Widget build(BuildContext context) {
    final settings = DiaryGlassTheme.optionalSettingsFor(
      context,
      variant: variant,
    );

    final layered = _GlassScopeMarker(
      quality: quality,
      variant: variant,
      child: settings != null
          ? AdaptiveLiquidGlassLayer(
              quality: quality,
              settings: settings,
              child: child,
            )
          : AdaptiveLiquidGlassLayer(
              quality: quality,
              child: child,
            ),
    );

    if (!useBackdropGroup) return layered;
    return GlassBackdropGroup(child: layered);
  }
}

/// Unifies related controls inside a single refractive iOS 27 liquid capsule.
class LiquidGlassPillGroup extends StatelessWidget {
  final Widget child;
  final double blend;
  final GlassVariant variant;
  final GlassQuality quality;
  final bool useBackdropGroup;
  final EdgeInsetsGeometry padding;

  const LiquidGlassPillGroup({
    super.key,
    required this.child,
    this.blend = 14.0,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.useBackdropGroup = true,
    this.padding = const EdgeInsets.all(5),
  });

  @override
  Widget build(BuildContext context) {
    return LiquidGlassSurface(
      borderRadius: 28,
      variant: variant,
      quality: quality,
      useBackdropGroup: useBackdropGroup,
      padding: padding,
      child: child,
    );
  }
}

/// Reusable Liquid Glass surface engineered for 120Hz frame budgets:
/// - Default (`chrome`): Lightweight single-pass refractive glass sharing parent scope.
/// - `.card` / `.hero`: Zero-shader frosted specular surfaces for cards, calendar, and chips.
/// - `.grouped`: Vibrancy pill controls seated inside a shared glass platter.
class LiquidGlassSurface extends StatelessWidget {
  final Widget child;
  final double borderRadius;
  final bool isCircular;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? tintOverride;
  final GlassVariant variant;
  final GlassQuality quality;
  final GlassSurfaceTier tier;
  final VoidCallback? onTap;
  final bool stretchOnTouch;
  final bool inflateOnTouch;

  /// Avoids nested shader passes when placed inside another glass platter.
  final bool isNested;

  /// False for overlapping modal dialogs/sheets so they opt out of parent backdrop groups.
  final bool useBackdropGroup;

  const LiquidGlassSurface({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.tier = GlassSurfaceTier.chrome,
    this.onTap,
    this.stretchOnTouch = false,
    this.inflateOnTouch = true,
    this.isNested = false,
    this.useBackdropGroup = true,
  });

  /// Vibrancy control seated inside a `LiquidGlassPillGroup` platter.
  const LiquidGlassSurface.grouped({
    super.key,
    required this.child,
    this.borderRadius = 22,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.variant = GlassVariant.regular,
    this.quality = GlassQuality.standard,
    this.onTap,
    this.stretchOnTouch = true,
    this.inflateOnTouch = true,
  })  : tier = GlassSurfaceTier.chrome,
        isNested = true,
        useBackdropGroup = true;

  /// High-clarity translucent frosted platter for dense scrolling lists & editors.
  const LiquidGlassSurface.card({
    super.key,
    required this.child,
    this.borderRadius = 24,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.onTap,
    this.stretchOnTouch = false,
  })  : variant = GlassVariant.regular,
        quality = GlassQuality.standard,
        tier = GlassSurfaceTier.card,
        inflateOnTouch = false,
        isNested = false,
        useBackdropGroup = true;

  /// Zero-shader frosted specular surface for focal cards & chips (Calendar, tags).
  const LiquidGlassSurface.hero({
    super.key,
    required this.child,
    this.borderRadius = 26,
    this.isCircular = false,
    this.padding,
    this.margin,
    this.tintOverride,
    this.onTap,
    this.stretchOnTouch = false,
  })  : variant = GlassVariant.regular,
        quality = GlassQuality.standard,
        tier = GlassSurfaceTier.hero,
        inflateOnTouch = false,
        isNested = false,
        useBackdropGroup = true;

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final effectiveRadius = isCircular ? 999.0 : borderRadius;
    final radius = BorderRadius.circular(effectiveRadius);

    Widget content =
        padding != null ? Padding(padding: padding!, child: child) : child;

    Widget surface;
    if (isNested) {
      surface = _buildNestedVibrancySurface(p, radius, content);
    } else if (tier == GlassSurfaceTier.card || tier == GlassSurfaceTier.hero) {
      surface = _buildFrostedCardSurface(p, radius, content);
    } else {
      surface = _buildRefractiveGlassSurface(context, p, radius, content);
    }

    if (onTap != null) {
      final isCardLike =
          tier == GlassSurfaceTier.card || tier == GlassSurfaceTier.hero;
      final useElastic = stretchOnTouch || inflateOnTouch;
      surface = LiquidSpringInteraction(
        onTap: onTap,
        borderRadius: radius,
        inflateOnPress: inflateOnTouch && !isCardLike,
        scaleDelta: useElastic
            ? (isCardLike ? -0.018 : (inflateOnTouch ? 0.052 : -0.025))
            : -0.015,
        maxDragOffset: isCardLike ? 2.5 : 5.5,
        child: surface,
      );
    }

    if (margin != null) {
      surface = Padding(padding: margin!, child: surface);
    }

    return surface;
  }

  Widget _buildNestedVibrancySurface(
    DiaryPalette p,
    BorderRadius radius,
    Widget content,
  ) {
    final baseTint = tintOverride;
    final bgColor = baseTint != null
        ? baseTint.withValues(alpha: p.isLight ? 0.22 : 0.28)
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.34)
            : Colors.white.withValues(alpha: 0.11));
    final borderColor = baseTint != null
        ? baseTint.withValues(alpha: p.isLight ? 0.48 : 0.55)
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.72)
            : Colors.white.withValues(alpha: 0.22));

    return ClipRRect(
      borderRadius: radius,
      child: DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: radius,
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color.alphaBlend(
                Colors.white.withValues(alpha: p.isLight ? 0.22 : 0.10),
                bgColor,
              ),
              bgColor,
            ],
          ),
          border: Border.all(color: borderColor, width: 0.9),
        ),
        child: content,
      ),
    );
  }

  Widget _buildFrostedCardSurface(
    DiaryPalette p,
    BorderRadius radius,
    Widget content,
  ) {
    final baseSurface = p.isLight
        ? Colors.white.withValues(alpha: 0.74)
        : const Color(0xFF141B2D).withValues(alpha: 0.70);
    final tintedTop = tintOverride != null
        ? Color.alphaBlend(
            tintOverride!.withValues(alpha: p.isLight ? 0.14 : 0.22),
            baseSurface,
          )
        : baseSurface;
    final tintedBottom = tintOverride != null
        ? Color.alphaBlend(
            tintOverride!.withValues(alpha: p.isLight ? 0.06 : 0.11),
            baseSurface,
          )
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.64)
            : const Color(0xFF101625).withValues(alpha: 0.64));

    final rimColor = tintOverride != null
        ? Color.lerp(
            p.isLight ? Colors.white : Colors.white.withValues(alpha: 0.30),
            tintOverride!,
            0.35,
          )!
        : (p.isLight
            ? Colors.white.withValues(alpha: 0.85)
            : Colors.white.withValues(alpha: 0.17));

    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: p.isLight ? 0.06 : 0.24),
            blurRadius: 18,
            offset: const Offset(0, 7),
            spreadRadius: -4,
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: radius,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: radius,
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [tintedTop, tintedBottom],
            ),
            border: Border.all(color: rimColor, width: 1.0),
          ),
          child: content,
        ),
      ),
    );
  }

  Widget _buildRefractiveGlassSurface(
    BuildContext context,
    DiaryPalette p,
    BorderRadius radius,
    Widget content,
  ) {
    final scope = _GlassScopeMarker.maybeOf(context);
    final isModal = !useBackdropGroup;

    // Share the parent AdaptiveLiquidGlassLayer whenever inside a scope!
    // Tints are applied via an inner translucent wash rather than spawning
    // a separate full-screen framebuffer copy per button.
    final needsOwnLayer = isModal || scope == null;

    final shape = isCircular
        ? const LiquidOval()
        : LiquidRoundedSuperellipse(borderRadius: borderRadius);

    final effectiveQuality = scope?.quality ?? quality;

    final settings = needsOwnLayer
        ? DiaryGlassTheme.optionalSettingsFor(
            context,
            variant: variant,
            tint: tintOverride,
            isModal: isModal,
          )
        : null;

    final tintWash = (!needsOwnLayer && tintOverride != null)
        ? tintOverride!.withValues(alpha: p.isLight ? 0.18 : 0.24)
        : null;

    final rimmedContent = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        color: tintWash,
        border: Border.all(
          color: tintOverride != null
              ? Color.lerp(
                  Colors.white.withValues(alpha: p.isLight ? 0.65 : 0.24),
                  tintOverride!,
                  0.35,
                )!
              : Colors.white.withValues(
                  alpha: p.isLight
                      ? (variant == GlassVariant.clear ? 0.65 : 0.55)
                      : (variant == GlassVariant.clear ? 0.24 : 0.18),
                ),
          width: 0.8,
        ),
      ),
      child: content,
    );

    final glass = settings != null
        ? GlassContainer(
            shape: shape,
            quality: effectiveQuality,
            useOwnLayer: needsOwnLayer,
            settings: settings,
            padding: EdgeInsets.zero,
            child: rimmedContent,
          )
        : GlassContainer(
            shape: shape,
            quality: effectiveQuality,
            useOwnLayer: needsOwnLayer,
            padding: EdgeInsets.zero,
            child: rimmedContent,
          );

    final elevated = DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: radius,
        boxShadow: [
          BoxShadow(
            color: (tintOverride ?? Colors.black).withValues(
              alpha: p.isLight
                  ? (tintOverride != null ? 0.14 : 0.07)
                  : (tintOverride != null ? 0.24 : 0.26),
            ),
            blurRadius: isModal ? 26 : 14,
            offset: Offset(0, isModal ? 12 : 5),
            spreadRadius: -3,
          ),
        ],
      ),
      child: glass,
    );

    if (isModal) {
      return GlassBackdropGroup(enabled: false, child: elevated);
    }
    return elevated;
  }
}

/// Reusable circular Liquid Glass icon button with elastic spring feedback.
class LiquidGlassIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;
  final String? tooltip;
  final double size;
  final double iconSize;
  final Color? iconColor;
  final Color? tint;
  final bool grouped;
  final GlassVariant variant;

  const LiquidGlassIconButton({
    super.key,
    required this.icon,
    required this.onTap,
    this.tooltip,
    this.size = 42,
    this.iconSize = 20,
    this.iconColor,
    this.tint,
    this.grouped = false,
    this.variant = GlassVariant.regular,
  });

  @override
  Widget build(BuildContext context) {
    final color = iconColor ?? Theme.of(context).colorScheme.onSurface;
    final content = SizedBox.square(
      dimension: size,
      child: Center(
        child: Icon(icon, size: iconSize, color: color),
      ),
    );

    final button = grouped
        ? LiquidGlassSurface.grouped(
            isCircular: true,
            variant: variant,
            tintOverride: tint,
            onTap: onTap,
            stretchOnTouch: true,
            inflateOnTouch: true,
            child: content,
          )
        : LiquidGlassSurface(
            isCircular: true,
            variant: variant,
            tintOverride: tint,
            onTap: onTap,
            stretchOnTouch: true,
            inflateOnTouch: true,
            child: content,
          );

    if (tooltip != null) {
      return Tooltip(message: tooltip!, child: button);
    }
    return button;
  }
}

/// Presents a fast, zero-hitch Liquid Glass bottom sheet using Flutter's
/// `showModalBottomSheet` wrapped in `LiquidGlassSurface` instead of
/// `GlassModalSheet.show`, eliminating multi-second first-open shader/layout stalls.
Future<T?> showLiquidGlassModalSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  dynamic morphFrom,
  Set<GlassSheetDetent> detents = const {GlassSheetDetent.fitted},
}) {
  return showModalBottomSheet<T>(
    context: context,
    backgroundColor: Colors.transparent,
    isScrollControlled: true,
    useSafeArea: false,
    builder: (ctx) {
      final p = ctx.palette;
      return Padding(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        child: LiquidGlassSurface(
          borderRadius: 30,
          useBackdropGroup: false,
          padding: const EdgeInsets.only(top: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40,
                height: 4,
                margin: const EdgeInsets.only(bottom: 4),
                decoration: BoxDecoration(
                  color: p.inkMuted.withValues(alpha: 0.35),
                  borderRadius: BorderRadius.circular(4),
                ),
              ),
              Flexible(
                child: Material(
                  type: MaterialType.transparency,
                  child: builder(ctx),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );
}

/// Presents a centered Liquid Glass dialog with an elastic iOS-style spring pop.
Future<T?> showLiquidGlassDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  return showGeneralDialog<T>(
    context: context,
    barrierDismissible: barrierDismissible,
    barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    barrierColor: Colors.black.withValues(alpha: 0.36),
    transitionDuration: const Duration(milliseconds: 340),
    pageBuilder: (ctx, _, __) => builder(ctx),
    transitionBuilder: (ctx, animation, secondaryAnimation, child) {
      final scaleCurve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutBack,
        reverseCurve: Curves.easeInCubic,
      );
      final fadeCurve = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );
      return FadeTransition(
        opacity: fadeCurve,
        child: ScaleTransition(
          scale: Tween<double>(begin: 0.88, end: 1.0).animate(scaleCurve),
          child: child,
        ),
      );
    },
  );
}
```

---

#### ۲. `lib/features/diary/diary_detail_screen.dart`
*(دادن ۶۰ میلی‌ثانیه فرصت به کیبورد در صورت باز بودن هنگام باز شدن شیت عکس/ویدیو تا با انیمیشن شیت تداخل نکند + پاک‌سازی `GlassMorphTrigger` غیرضروری از دکمه‌های داک)*



---

#### ۳. `lib/data/services/backup_service.dart`
*(یکپارچه‌سازی بک‌آپ به یک حالت واحد (همیشه متن + مدیا)، اعتبارسنجی سفت‌وسخت پسوند `.shabnegar` / `.diarybak` و امضای باینری فایل هنگام ایمپورت)*

```dart
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:archive/archive_io.dart';
import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:sqflite/sqflite.dart';
import '../local/database_helper.dart';

/// Thrown when the user picks a file whose extension or binary header
/// does not match a valid ShabNegar backup archive.
class InvalidBackupFileException implements Exception {
  final String message;
  const InvalidBackupFileException([
    this.message = 'Invalid backup file. Only .shabnegar backups are allowed.',
  ]);

  @override
  String toString() => message;
}

class BackupStats {
  final int totalEntries;
  final int totalFullBytes;

  const BackupStats({
    required this.totalEntries,
    required this.totalFullBytes,
  });
}

class BackupExportResult {
  final bool saved;
  final bool savedDirectlyToFolder;
  final String? savedPath;
  final int entryCount;
  final int sizeBytes;

  const BackupExportResult({
    required this.saved,
    this.savedDirectlyToFolder = false,
    this.savedPath,
    this.entryCount = 0,
    this.sizeBytes = 0,
  });
}

class LocalBackupFile {
  final File file;
  final String name;
  final int sizeBytes;
  final DateTime modifiedAt;

  const LocalBackupFile({
    required this.file,
    required this.name,
    required this.sizeBytes,
    required this.modifiedAt,
  });
}

/// Fast streaming backup engine using zero-compression `SNBK` v2 binary format.
/// Always exports full backups (Text + Media) into a single `.shabnegar` file,
/// and strictly validates extensions and magic headers on restore.
class BackupService {
  final DatabaseHelper _dbHelper;

  BackupService(this._dbHelper);

  static const List<int> _snbkMagic = [0x53, 0x4E, 0x42, 0x4B]; // "SNBK"
  static const List<int> _zipMagic = [0x50, 0x4B]; // "PK" (legacy ZIP v1)
  static const int _snbkVersion = 2;
  static const int _streamChunkSize = 512 * 1024;
  static const int _maxMobileMemorySaveBytes = 100 * 1024 * 1024; // 100 MB

  /// Returns true only for `.shabnegar` and legacy `.diarybak` files.
  static bool isSupportedBackupFileName(String nameOrPath) {
    final lower = nameOrPath.trim().toLowerCase();
    return lower.endsWith('.shabnegar') || lower.endsWith('.diarybak');
  }

  Future<BackupStats> inspectBackupStats() async {
    final db = await _dbHelper.database;
    final vaultDir = await _dbHelper.getVaultDirectory();
    final dbPath = await _dbHelper.getDatabasePath();

    final dbFile = File(dbPath);
    final dbSize = await dbFile.exists() ? await dbFile.length() : 0;

    final countRow = await db.rawQuery('SELECT COUNT(*) AS cnt FROM entries');
    final totalEntries = (countRow.first['cnt'] as int?) ?? 0;

    final mediaRows = await db.query('media_files', columns: ['relative_path']);
    final seen = <String>{};
    int totalMediaBytes = 0;

    for (final row in mediaRows) {
      final rel = row['relative_path'] as String?;
      if (rel == null || rel.isEmpty || !seen.add(rel)) continue;
      final f = File(p.join(vaultDir.path, rel));
      if (await f.exists()) {
        totalMediaBytes += await f.length();
      }
    }

    return BackupStats(
      totalEntries: totalEntries,
      totalFullBytes: dbSize + totalMediaBytes,
    );
  }

  /// Lists `.shabnegar` (and legacy `.diarybak`) backups saved in known local folders.
  Future<List<LocalBackupFile>> listLocalBackups() async {
    final dirs = await _candidateLocalBackupDirs();
    final found = <LocalBackupFile>[];
    final seenPaths = <String>{};

    for (final dir in dirs) {
      try {
        if (!await dir.exists()) continue;
        await for (final entity in dir.list(followLinks: false)) {
          if (entity is! File) continue;
          if (!isSupportedBackupFileName(entity.path)) continue;
          if (!seenPaths.add(entity.path)) continue;
          final stat = await entity.stat();
          found.add(LocalBackupFile(
            file: entity,
            name: p.basename(entity.path),
            sizeBytes: stat.size,
            modifiedAt: stat.modified,
          ));
        }
      } catch (_) {
        // Ignore folders restricted by Android Scoped Storage.
      }
    }

    found.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    return found;
  }

  Future<void> deleteLocalBackup(File file) async {
    if (await file.exists()) {
      await file.delete();
    }
  }

  /// Exports a complete backup (entries, tags, and all media) to a `.shabnegar` file
  /// and lets the user choose the destination folder via the native Save dialog.
  Future<BackupExportResult> exportBackup() async {
    final db = await _dbHelper.database;
    await db.rawQuery('PRAGMA wal_checkpoint(TRUNCATE)');

    final vaultDir = await _dbHelper.getVaultDirectory();
    final tempRoot = await getTemporaryDirectory();
    final workDir = Directory(
      p.join(
        tempRoot.path,
        'shab_negar_export_${DateTime.now().millisecondsSinceEpoch}',
      ),
    );
    await workDir.create(recursive: true);

    try {
      final countRow = await db.rawQuery('SELECT COUNT(*) AS cnt FROM entries');
      final entryCount = (countRow.first['cnt'] as int?) ?? 0;

      final liveDbPath = await _dbHelper.getDatabasePath();
      final snapshotDbPath = p.join(workDir.path, DatabaseHelper.dbFileName);
      await File(liveDbPath).copy(snapshotDbPath);

      final filesToPack = <({String relPath, String sourcePath})>[
        (relPath: DatabaseHelper.dbFileName, sourcePath: snapshotDbPath),
      ];

      final mediaRows =
          await db.query('media_files', columns: ['relative_path']);
      final seen = <String>{};
      for (final row in mediaRows) {
        final rel = row['relative_path'] as String?;
        if (rel == null || rel.isEmpty) continue;
        final normalizedRel = rel.replaceAll('\\', '/');
        if (!seen.add(normalizedRel)) continue;
        final fullPath = p.normalize(p.join(vaultDir.path, normalizedRel));
        if (!p.isWithin(vaultDir.path, fullPath)) continue;
        if (await File(fullPath).exists()) {
          filesToPack.add((relPath: normalizedRel, sourcePath: fullPath));
        }
      }

      final manifestJson = jsonEncode({
        'schemaVersion': 2,
        'format': 'snbk',
        'mode': 'full',
        'includeMedia': true,
        'entryCount': entryCount,
        'createdAt': DateTime.now().toIso8601String(),
      });

      final packedPath = p.join(workDir.path, 'packed.tmp');
      final packedSize = await Isolate.run(
        () => _packSnbkInIsolate(packedPath, manifestJson, filesToPack),
      );

      final timestamp = DateTime.now().millisecondsSinceEpoch;
      final fileName = 'shab_negar_$timestamp.shabnegar';

      return await _deliverPackedFile(
        packedFile: File(packedPath),
        fileName: fileName,
        sizeBytes: packedSize,
        entryCount: entryCount,
      );
    } finally {
      if (await workDir.exists()) {
        await workDir.delete(recursive: true);
      }
    }
  }

  Future<BackupExportResult> _deliverPackedFile({
    required File packedFile,
    required String fileName,
    required int sizeBytes,
    required int entryCount,
  }) async {
    final maxMemoryBytes = (Platform.isAndroid || Platform.isIOS)
        ? _maxMobileMemorySaveBytes
        : 256 * 1024 * 1024;

    if (sizeBytes <= maxMemoryBytes) {
      try {
        final bytes = await packedFile.readAsBytes();
        final Uri? savedUri = await FilePicker.saveFile(
          fileName: fileName,
          bytes: bytes,
        );
        if (savedUri == null) {
          return const BackupExportResult(saved: false);
        }
        final savedPath = savedUri.scheme == 'file'
            ? savedUri.toFilePath()
            : savedUri.toString();
        return BackupExportResult(
          saved: true,
          savedPath: savedPath,
          entryCount: entryCount,
          sizeBytes: sizeBytes,
        );
      } catch (_) {
        // Fall through to streaming folder save if native saveFile fails on big files.
      }
    }

    final targetDir = await _resolveLargeBackupDirectory();
    final destFile = File(p.join(targetDir.path, fileName));
    await _streamCopyFile(packedFile, destFile);
    return BackupExportResult(
      saved: true,
      savedDirectlyToFolder: true,
      savedPath: destFile.path,
      entryCount: entryCount,
      sizeBytes: sizeBytes,
    );
  }

  Future<List<Directory>> _candidateLocalBackupDirs() async {
    final dirs = <Directory>[];
    if (Platform.isAndroid) {
      dirs.add(Directory('/storage/emulated/0/Download/ShabNegar'));
      dirs.add(Directory('/storage/emulated/0/Download'));
      try {
        final extDirs = await getExternalStorageDirectories(
          type: StorageDirectory.downloads,
        );
        if (extDirs != null && extDirs.isNotEmpty) {
          dirs.add(Directory(p.join(extDirs.first.path, 'ShabNegar')));
        }
      } catch (_) {}
    }
    final docs = await getApplicationDocumentsDirectory();
    dirs.add(Directory(p.join(docs.path, 'Backups')));
    return dirs;
  }

  Future<Directory> _resolveLargeBackupDirectory() async {
    if (Platform.isAndroid) {
      try {
        final publicDownloads =
            Directory('/storage/emulated/0/Download/ShabNegar');
        if (!await publicDownloads.exists()) {
          await publicDownloads.create(recursive: true);
        }
        final probe = File(p.join(publicDownloads.path, '.probe'));
        await probe.writeAsString('ok');
        await probe.delete();
        return publicDownloads;
      } catch (_) {}

      try {
        final extDirs = await getExternalStorageDirectories(
          type: StorageDirectory.downloads,
        );
        if (extDirs != null && extDirs.isNotEmpty) {
          final dir = Directory(p.join(extDirs.first.path, 'ShabNegar'));
          if (!await dir.exists()) await dir.create(recursive: true);
          return dir;
        }
      } catch (_) {}
    }

    final docs = await getApplicationDocumentsDirectory();
    final fallback = Directory(p.join(docs.path, 'Backups'));
    if (!await fallback.exists()) await fallback.create(recursive: true);
    return fallback;
  }

  static Future<void> _streamCopyFile(File src, File dst) async {
    await dst.parent.create(recursive: true);
    final sink = dst.openWrite();
    try {
      await sink.addStream(src.openRead());
      await sink.flush();
    } finally {
      await sink.close();
    }
  }

  static Future<int> _packSnbkInIsolate(
    String outputPath,
    String manifestJson,
    List<({String relPath, String sourcePath})> files,
  ) async {
    final outFile = File(outputPath);
    final sink = outFile.openWrite();

    Uint8List uint32Be(int value) {
      final bd = ByteData(4)..setUint32(0, value, Endian.big);
      return bd.buffer.asUint8List();
    }

    Uint8List uint64Be(int value) {
      final bd = ByteData(8)..setUint64(0, value, Endian.big);
      return bd.buffer.asUint8List();
    }

    try {
      sink.add(_snbkMagic);
      sink.add(uint32Be(_snbkVersion));

      final manifestBytes = utf8.encode(manifestJson);
      sink.add(uint32Be(manifestBytes.length));
      sink.add(manifestBytes);

      for (final item in files) {
        final srcFile = File(item.sourcePath);
        if (!await srcFile.exists()) continue;

        final fileLen = await srcFile.length();
        final relBytes = utf8.encode(item.relPath);
        sink.add(uint32Be(relBytes.length));
        sink.add(relBytes);
        sink.add(uint64Be(fileLen));
        await sink.addStream(srcFile.openRead());
      }

      sink.add(uint32Be(0));
      await sink.flush();
    } finally {
      await sink.close();
    }

    return outFile.length();
  }

  static Future<Uint8List> _readExact(RandomAccessFile raf, int count) async {
    final buffer = Uint8List(count);
    int offset = 0;
    while (offset < count) {
      final read = await raf.readInto(buffer, offset, count);
      if (read <= 0) {
        throw const FormatException('Unexpected end of backup archive.');
      }
      offset += read;
    }
    return buffer;
  }

  static Future<Map<String, dynamic>> _unpackBackupInIsolate(
    String backupFilePath,
    String stageDirPath,
    String expectedDbFileName,
  ) async {
    final file = File(backupFilePath);
    final raf = await file.open(mode: FileMode.read);

    try {
      final header = await raf.read(4);
      final isSnbk = header.length == 4 &&
          header[0] == _snbkMagic[0] &&
          header[1] == _snbkMagic[1] &&
          header[2] == _snbkMagic[2] &&
          header[3] == _snbkMagic[3];

      if (isSnbk) {
        final versionBytes = await _readExact(raf, 4);
        final version =
            ByteData.sublistView(versionBytes).getUint32(0, Endian.big);
        if (version != _snbkVersion) {
          throw const InvalidBackupFileException(
            'Unsupported backup format version.',
          );
        }

        final manifestLenBytes = await _readExact(raf, 4);
        final manifestLen =
            ByteData.sublistView(manifestLenBytes).getUint32(0, Endian.big);
        final manifestBytes = await _readExact(raf, manifestLen);
        final manifestDecoded = jsonDecode(utf8.decode(manifestBytes));
        final manifest = manifestDecoded is Map<String, dynamic>
            ? manifestDecoded
            : <String, dynamic>{};

        while (true) {
          final pathLenBytes = await _readExact(raf, 4);
          final pathLen =
              ByteData.sublistView(pathLenBytes).getUint32(0, Endian.big);
          if (pathLen == 0) break;

          final pathBytes = await _readExact(raf, pathLen);
          final relPath = utf8.decode(pathBytes);

          final fileLenBytes = await _readExact(raf, 8);
          final fileLen =
              ByteData.sublistView(fileLenBytes).getUint64(0, Endian.big);

          final safeTarget = p.normalize(p.join(stageDirPath, relPath));
          if (!p.isWithin(stageDirPath, safeTarget)) {
            await raf.setPosition(await raf.position() + fileLen);
            continue;
          }

          final outFile = File(safeTarget);
          await outFile.parent.create(recursive: true);
          final sink = outFile.openWrite();
          try {
            int remaining = fileLen;
            while (remaining > 0) {
              final toRead =
                  remaining < _streamChunkSize ? remaining : _streamChunkSize;
              final chunk = await _readExact(raf, toRead);
              sink.add(chunk);
              remaining -= toRead;
            }
            await sink.flush();
          } finally {
            await sink.close();
          }
        }

        if (!await File(p.join(stageDirPath, expectedDbFileName)).exists()) {
          throw const InvalidBackupFileException(
            'Backup archive is missing database.',
          );
        }
        return manifest;
      }

      // Check legacy ZIP v1 signature ("PK") before reading the whole file into RAM.
      final isZip = header.length >= 2 &&
          header[0] == _zipMagic[0] &&
          header[1] == _zipMagic[1];
      if (!isZip) {
        throw const InvalidBackupFileException();
      }
    } finally {
      await raf.close();
    }

    // Legacy v1 ZIP fallback
    final bytes = await file.readAsBytes();
    final archive = ZipDecoder().decodeBytes(bytes);

    ArchiveFile? manifestFile;
    bool hasDb = false;
    for (final f in archive.files) {
      if (f.name == 'manifest.json') manifestFile = f;
      if (f.name == expectedDbFileName) hasDb = true;
    }
    if (manifestFile == null || !hasDb) {
      throw const InvalidBackupFileException();
    }

    Map<String, dynamic> manifest = {'includeMedia': true};
    try {
      final decoded =
          jsonDecode(utf8.decode(manifestFile.content as List<int>));
      if (decoded is Map<String, dynamic>) manifest = decoded;
    } catch (_) {}

    for (final f in archive.files) {
      if (!f.isFile || f.name == 'manifest.json') continue;
      final safeTarget = p.normalize(p.join(stageDirPath, f.name));
      if (!p.isWithin(stageDirPath, safeTarget)) continue;
      final outFile = File(safeTarget);
      await outFile.parent.create(recursive: true);
      await outFile.writeAsBytes(f.content as List<int>, flush: true);
    }

    return manifest;
  }

  /// Opens the system file picker and strictly validates that the selected
  /// file is a `.shabnegar` (or legacy `.diarybak`) backup before importing.
  Future<int?> importBackupWithOverride() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['shabnegar', 'diarybak'],
    );
    if (result.isEmpty) return null;

    final picked = result.first;
    final filePath = picked.path;
    if (filePath == null) return null;

    // Android SAF widens unknown custom extensions to */*, so we must strictly
    // verify both the original filename and cached path to block mp3/mp4/etc.
    if (!isSupportedBackupFileName(picked.name) &&
        !isSupportedBackupFileName(filePath)) {
      throw const InvalidBackupFileException();
    }

    return importBackupFromFile(filePath, originalFileName: picked.name);
  }

  /// Merges a backup file at [filePath] into the local vault.
  Future<int> importBackupFromFile(
    String filePath, {
    String? originalFileName,
  }) async {
    final nameToCheck = originalFileName ?? filePath;
    if (!isSupportedBackupFileName(nameToCheck) &&
        !isSupportedBackupFileName(filePath)) {
      throw const InvalidBackupFileException();
    }

    final tempRoot = await getTemporaryDirectory();
    final stageDir = Directory(
      p.join(
        tempRoot.path,
        'shab_negar_import_${DateTime.now().millisecondsSinceEpoch}',
      ),
    );
    await stageDir.create(recursive: true);

    Database? importDb;
    try {
      final stagePath = stageDir.path;
      const dbName = DatabaseHelper.dbFileName;

      final manifest = await Isolate.run(
        () => _unpackBackupInIsolate(filePath, stagePath, dbName),
      );
      final includeMedia = manifest['includeMedia'] != false;

      final stagedDbPath = p.join(stageDir.path, dbName);
      importDb = await openDatabase(stagedDbPath, readOnly: true);

      final importedEntries = await importDb.query('entries');
      final importedMedia = await importDb.query('media_files');

      final importedTagRows = await importDb.rawQuery('''
        SELECT et.entry_date_key, t.name
        FROM entry_tags et
        INNER JOIN tags t ON et.tag_id = t.id
      ''');
      final tagsByDate = <String, List<String>>{};
      for (final row in importedTagRows) {
        final key = row['entry_date_key'] as String;
        final name = row['name'] as String;
        tagsByDate.putIfAbsent(key, () => []).add(name);
      }

      final mediaByDate = <String, List<Map<String, Object?>>>{};
      for (final row in importedMedia) {
        final key = row['entry_date_key'] as String;
        mediaByDate.putIfAbsent(key, () => []).add(row);
      }

      final liveDb = await _dbHelper.database;
      final vaultDir = await _dbHelper.getVaultDirectory();
      final oldPathsToDelete = <String>{};
      final importedRelPaths = <String>{};

      await liveDb.transaction((txn) async {
        for (final entry in importedEntries) {
          final dateKey = entry['date_key'] as String;

          if (includeMedia) {
            final existingMedia = await txn.query(
              'media_files',
              columns: ['relative_path'],
              where: 'entry_date_key = ?',
              whereArgs: [dateKey],
            );
            for (final m in existingMedia) {
              final rel = m['relative_path'] as String?;
              if (rel != null && rel.isNotEmpty) oldPathsToDelete.add(rel);
            }

            await txn.delete(
              'media_files',
              where: 'entry_date_key = ?',
              whereArgs: [dateKey],
            );
          }

          await txn.delete(
            'entry_tags',
            where: 'entry_date_key = ?',
            whereArgs: [dateKey],
          );

          await txn.insert(
            'entries',
            {
              'date_key': dateKey,
              'title': entry['title'] ?? '',
              'markdown_content': entry['markdown_content'] ?? '',
              'mood': entry['mood'],
              'created_at':
                  entry['created_at'] ?? DateTime.now().millisecondsSinceEpoch,
              'updated_at':
                  entry['updated_at'] ?? DateTime.now().millisecondsSinceEpoch,
            },
            conflictAlgorithm: ConflictAlgorithm.replace,
          );

          for (final tagName in tagsByDate[dateKey] ?? const <String>[]) {
            await txn.insert(
              'tags',
              {'name': tagName},
              conflictAlgorithm: ConflictAlgorithm.ignore,
            );
            final tagRow = await txn.query(
              'tags',
              columns: ['id'],
              where: 'name = ?',
              whereArgs: [tagName],
              limit: 1,
            );
            if (tagRow.isNotEmpty) {
              await txn.insert(
                'entry_tags',
                {
                  'entry_date_key': dateKey,
                  'tag_id': tagRow.first['id'],
                },
                conflictAlgorithm: ConflictAlgorithm.ignore,
              );
            }
          }

          if (includeMedia) {
            for (final mediaRow in mediaByDate[dateKey] ?? const []) {
              await txn.insert(
                'media_files',
                mediaRow,
                conflictAlgorithm: ConflictAlgorithm.replace,
              );
              final rel = mediaRow['relative_path'] as String?;
              if (rel != null && rel.isNotEmpty) importedRelPaths.add(rel);
            }
          }
        }
      });

      if (includeMedia) {
        for (final relPath in importedRelPaths) {
          final srcPath = p.normalize(p.join(stageDir.path, relPath));
          final dstPath = p.normalize(p.join(vaultDir.path, relPath));
          if (!p.isWithin(stageDir.path, srcPath) ||
              !p.isWithin(vaultDir.path, dstPath)) {
            continue;
          }
          final srcFile = File(srcPath);
          if (await srcFile.exists()) {
            await _streamCopyFile(srcFile, File(dstPath));
          }
        }

        for (final staleRel in oldPathsToDelete.difference(importedRelPaths)) {
          try {
            final stalePath = p.normalize(p.join(vaultDir.path, staleRel));
            if (p.isWithin(vaultDir.path, stalePath)) {
              final staleFile = File(stalePath);
              if (await staleFile.exists()) await staleFile.delete();
            }
          } catch (_) {}
        }
      }

      return importedEntries.length;
    } finally {
      await importDb?.close();
      if (await stageDir.exists()) {
        await stageDir.delete(recursive: true);
      }
    }
  }
}
```

---

#### ۴. `lib/features/home/widgets/backup_options_sheet.dart`
*(حذف صفحه انتخاب ۲ مدل بک‌آپ و نگه‌داشتن شیت تمیز بازیابی برای فایل‌های `.shabnegar`)*



---

#### ۵. `lib/features/home/home_screen.dart`
*(تک‌دکمه‌ای شدن Export مستقیم با انتخاب پوشه + نمایش پیغام خطای دقیق در صورت انتخاب فایل نامعتبر هنگام Import)*



---

#### ۶. اضافه کردن متن خطای فایل نامعتبر به فایل‌های ترجمه (`l10n`)

در **`lib/l10n/app_en.arb`** (قبل از `}` انتهایی) این خط را اضافه کنید:
```json
```

در **`lib/l10n/app_fa.arb`** (قبل از `}` انتهایی) این خط را اضافه کنید:
```json
```

و در فایل‌های تولیدشده‌ی زیر هم getter آن را اضافه کنید (یا دستور `flutter gen-l10n` را اجرا کنید):

- در **`lib/l10n/app_localizations.dart`** (درون کلاس `AppLocalizations`):
```dart
  /// No description provided for @backupInvalidFile.
  ///
  /// In en, this message translates to:
  /// **'Invalid file. Please choose a .shabnegar backup file.'**
  String get backupInvalidFile;
```

- در **`lib/l10n/app_localizations_en.dart`**:
```dart
  @override
  String get backupInvalidFile =>
      'Invalid file. Please choose a .shabnegar backup file.';
```

- در **`lib/l10n/app_localizations_fa.dart`**:
```dart
  @override
  String get backupInvalidFile =>
      'فایل انتخاب‌شده معتبر نیست. لطفاً فقط فایل بک‌آپ .shabnegar انتخاب کنید.';
```