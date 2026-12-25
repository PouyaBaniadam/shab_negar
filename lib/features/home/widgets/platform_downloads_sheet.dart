import 'dart:io' show Platform;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/theme/diary_palette.dart';
import '../../../core/widgets/diary_glass_toast.dart';
import '../../../core/widgets/liquid_glass_surface.dart';
import '../../../core/widgets/liquid_spring_interaction.dart';
import '../../../l10n/l10n_extension.dart';

class PlatformDownloadsSheet extends StatelessWidget {
  static const String repoUrl = 'https://github.com/PouyaBaniadam/shab_negar';
  static const String androidApkUrl =
      'https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar.apk';
  static const String linuxDebUrl =
      'https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-linux-x64.deb';
  static const String windowsSetupUrl =
      'https://github.com/PouyaBaniadam/shab_negar/releases/latest/download/shabnegar-windows-setup.exe';

  const PlatformDownloadsSheet({super.key});

  static Future<void> show(BuildContext context) {
    return showLiquidGlassModalSheet<void>(
      context: context,
      builder: (_) => const PlatformDownloadsSheet(),
    );
  }

  Future<void> _copyLink(BuildContext context, String url) async {
    final msg = context.l10n.downloadsLinkCopied;
    await Clipboard.setData(ClipboardData(text: url));
    if (!context.mounted) return;
    DiaryGlassToast.show(
      context,
      message: msg,
      tone: DiaryToastTone.success,
      icon: Icons.copy_rounded,
    );
  }

  Future<void> _openLink(BuildContext context, String url) async {
    try {
      final ok = await launchUrl(
        Uri.parse(url),
        mode: LaunchMode.externalApplication,
      );
      if (!ok && context.mounted) {
        await _copyLink(context, url);
      }
    } catch (_) {
      if (context.mounted) {
        await _copyLink(context, url);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    final platforms = [
      (
        title: 'Android',
        subtitle: l.downloadsAndroidSubtitle,
        extensionBadge: '.apk',
        icon: Icons.android_rounded,
        color: const Color(0xFF10B981),
        url: androidApkUrl,
        isCurrent: Platform.isAndroid,
      ),
      (
        title: 'Linux (x64)',
        subtitle: l.downloadsLinuxSubtitle,
        extensionBadge: '.deb',
        icon: Icons.terminal_rounded,
        color: const Color(0xFFF59E0B),
        url: linuxDebUrl,
        isCurrent: Platform.isLinux,
      ),
      (
        title: 'Windows (x64)',
        subtitle: l.downloadsWindowsSubtitle,
        extensionBadge: '.exe',
        icon: Icons.desktop_windows_rounded,
        color: const Color(0xFF3B82F6),
        url: windowsSetupUrl,
        isCurrent: Platform.isWindows,
      ),
    ];

    return SafeArea(
      top: false,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: p.accent.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(Icons.devices_rounded, color: p.accent, size: 20),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l.downloadsSheetTitle,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 16,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      Text(
                        l.downloadsSheetSubtitle,
                        style: TextStyle(color: p.inkMuted, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                LiquidGlassIconButton(
                  grouped: true,
                  size: 34,
                  iconSize: 18,
                  icon: Icons.close_rounded,
                  iconColor: p.inkMuted,
                  onTap: () => Navigator.of(context).pop(),
                ),
              ],
            ),
            const SizedBox(height: 14),
            for (int i = 0; i < platforms.length; i++) ...[
              if (i > 0) const SizedBox(height: 8),
              _DownloadTile(
                title: platforms[i].title,
                subtitle: platforms[i].subtitle,
                extensionBadge: platforms[i].extensionBadge,
                icon: platforms[i].icon,
                accent: platforms[i].color,
                isCurrent: platforms[i].isCurrent,
                onDownload: () => _openLink(context, platforms[i].url),
                onCopy: () => _copyLink(context, platforms[i].url),
              ),
            ],
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: () => _openLink(context, repoUrl),
              icon: const Icon(Icons.code_rounded, size: 18),
              label: Text(l.downloadsGithubRepo),
            ),
          ],
        ),
      ),
    );
  }
}

class _DownloadTile extends StatelessWidget {
  final String title;
  final String subtitle;
  final String extensionBadge;
  final IconData icon;
  final Color accent;
  final bool isCurrent;
  final VoidCallback onDownload;
  final VoidCallback onCopy;

  const _DownloadTile({
    required this.title,
    required this.subtitle,
    required this.extensionBadge,
    required this.icon,
    required this.accent,
    required this.isCurrent,
    required this.onDownload,
    required this.onCopy,
  });

  @override
  Widget build(BuildContext context) {
    final p = context.palette;
    final l = context.l10n;

    return LiquidSpringInteraction(
      onTap: onDownload,
      borderRadius: BorderRadius.circular(18),
      inflateOnPress: false,
      scaleDelta: -0.015,
      maxDragOffset: 2.5,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          color: p.isLight
              ? Colors.white.withValues(alpha: 0.56)
              : Colors.white.withValues(alpha: 0.08),
          border: Border.all(
            color: isCurrent
                ? accent.withValues(alpha: 0.55)
                : (p.isLight
                      ? Colors.white.withValues(alpha: 0.78)
                      : Colors.white.withValues(alpha: 0.15)),
            width: isCurrent ? 1.3 : 1.0,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                color: accent.withValues(alpha: 0.18),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(icon, color: accent, size: 22),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        title,
                        textDirection: TextDirection.ltr,
                        style: TextStyle(
                          color: p.ink,
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      if (isCurrent) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: accent.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            l.downloadsCurrentDevice,
                            style: TextStyle(
                              color: accent,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(color: p.inkMuted, fontSize: 12),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Directionality(
                        textDirection: TextDirection.ltr,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 6,
                            vertical: 1.5,
                          ),
                          decoration: BoxDecoration(
                            color: p.isLight
                                ? Colors.black.withValues(alpha: 0.06)
                                : Colors.white.withValues(alpha: 0.10),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            extensionBadge,
                            style: TextStyle(
                              fontFamily: 'monospace',
                              color: p.inkMuted,
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              tooltip: l.downloadsCopyLink,
              visualDensity: VisualDensity.compact,
              onPressed: onCopy,
              icon: Icon(Icons.copy_rounded, size: 17, color: p.inkMuted),
            ),
            Icon(Icons.download_rounded, size: 19, color: accent),
          ],
        ),
      ),
    );
  }
}
