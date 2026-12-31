import 'package:flutter/material.dart';

import '../../core/media_engine/media_models.dart';
import '../../core/media_engine/platform_presets.dart';
import '../../state/clip_state.dart';

/// Live aspect-ratio canvas preview showing Safe-Zone Guides, Hook Banner,
/// RTL/Indic caption preview, and Watermark placement (never burned into video).
class SafeZonePreview extends StatelessWidget {
  const SafeZonePreview({required this.clipState, super.key});

  final ClipStudioState clipState;

  @override
  Widget build(BuildContext context) {
    final preset = PlatformPresets.byId(clipState.platformPreset);
    final ratio = clipState.aspect.width / clipState.aspect.height;
    final align = _wmAlignment(clipState.watermarkPosition);

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxHeight: 340, maxWidth: 280),
        child: AspectRatio(
          aspectRatio: ratio,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: <Color>[Color(0xFF1E293B), Color(0xFF0F172A)],
              ),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white24),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(17),
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  if (clipState.cropFocus == CropFocusMode.splitScreen)
                    Column(
                      children: <Widget>[
                        Expanded(
                          flex: (clipState.splitMainFraction * 100).round(),
                          child: Container(
                            color: clipState.splitMainOnTop
                                ? Colors.indigo.withValues(alpha: 0.30)
                                : Colors.teal.withValues(alpha: 0.25),
                            child: Center(
                              child: Text(
                                clipState.splitMainOnTop ? 'MAIN CLIP' : 'BG LOOP',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                        const Divider(height: 1, color: Colors.white30),
                        Expanded(
                          flex: ((1 - clipState.splitMainFraction) * 100).round(),
                          child: Container(
                            color: clipState.splitMainOnTop
                                ? Colors.teal.withValues(alpha: 0.25)
                                : Colors.indigo.withValues(alpha: 0.30),
                            child: Center(
                              child: Text(
                                clipState.splitMainOnTop ? 'BG LOOP' : 'MAIN CLIP',
                                style: const TextStyle(color: Colors.white70, fontSize: 11),
                              ),
                            ),
                          ),
                        ),
                      ],
                    )
                  else
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          const Icon(Icons.smart_display_outlined, size: 38, color: Colors.white38),
                          const SizedBox(height: 6),
                          Text(
                            '${preset.displayName} • ${clipState.aspect.label}',
                            style: const TextStyle(color: Colors.white60, fontSize: 11),
                          ),
                          Text(
                            clipState.cropFocus.name,
                            style: const TextStyle(color: Colors.white38, fontSize: 10),
                          ),
                        ],
                      ),
                    ),
                  if (clipState.enableHookBanner && clipState.hookBannerText.trim().isNotEmpty)
                    Positioned(
                      top: 22,
                      left: 14,
                      right: 14,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _hookBg(clipState.hookBannerTheme),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          clipState.hookBannerText,
                          textAlign: TextAlign.center,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          textDirection: clipState.captionLanguage.isRtl
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          style: TextStyle(
                            fontFamily: clipState.captionLanguage.fontFamily,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                            color: clipState.hookBannerTheme == HookBannerTheme.boldYellow ||
                                    clipState.hookBannerTheme == HookBannerTheme.cleanWhite
                                ? Colors.black
                                : Colors.white,
                          ),
                        ),
                      ),
                    ),
                  if (clipState.enableCaptions)
                    Align(
                      alignment: clipState.captionPosition == CaptionPosition.center
                          ? Alignment.center
                          : const Alignment(0, 0.56),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: Text(
                          clipState.captionLanguage.isRtl
                              ? 'اردو / عربی کیپشن'
                              : 'Auto Caption Sample',
                          textDirection: clipState.captionLanguage.isRtl
                              ? TextDirection.rtl
                              : TextDirection.ltr,
                          style: TextStyle(
                            fontFamily: clipState.captionLanguage.fontFamily,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                            color: switch (clipState.captionStyle) {
                              CaptionStylePreset.boldYellow => Colors.yellowAccent,
                              CaptionStylePreset.cleanWhite => Colors.white,
                              CaptionStylePreset.neonCyan => Colors.cyanAccent,
                            },
                          ),
                        ),
                      ),
                    ),
                  if (clipState.watermarkText.trim().isNotEmpty ||
                      clipState.watermarkImagePath != null)
                    Align(
                      alignment: align,
                      child: Padding(
                        padding: const EdgeInsets.all(10),
                        child: Opacity(
                          opacity: clipState.watermarkOpacity.clamp(0.1, 1.0),
                          child: Text(
                            clipState.watermarkImagePath != null
                                ? 'LOGO'
                                : clipState.watermarkText,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  if (clipState.showSafeZoneGuide)
                    LayoutBuilder(
                      builder: (_, box) {
                        final safe = preset.safeRect(Size(box.maxWidth, box.maxHeight));
                        return CustomPaint(painter: _SafeZonePainter(safe));
                      },
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Alignment _wmAlignment(WatermarkPosition pos) => switch (pos) {
        WatermarkPosition.topLeft => Alignment.topLeft,
        WatermarkPosition.topCenter => Alignment.topCenter,
        WatermarkPosition.topRight => Alignment.topRight,
        WatermarkPosition.bottomLeft => const Alignment(-1, 0.72),
        WatermarkPosition.bottomCenter => const Alignment(0, 0.72),
        WatermarkPosition.bottomRight => const Alignment(1, 0.72),
      };

  Color _hookBg(HookBannerTheme t) => switch (t) {
        HookBannerTheme.boldYellow => Colors.amberAccent,
        HookBannerTheme.darkPill => Colors.black87,
        HookBannerTheme.redAlert => Colors.redAccent.shade700,
        HookBannerTheme.cleanWhite => Colors.white,
      };
}

class _SafeZonePainter extends CustomPainter {
  _SafeZonePainter(this.safe);
  final Rect safe;

  @override
  void paint(Canvas canvas, Size size) {
    final danger = Paint()..color = Colors.redAccent.withValues(alpha: 0.18);
    canvas.drawRect(Rect.fromLTRB(0, 0, size.width, safe.top), danger);
    canvas.drawRect(Rect.fromLTRB(0, safe.bottom, size.width, size.height), danger);
    canvas.drawRect(Rect.fromLTRB(safe.right, safe.top, size.width, safe.bottom), danger);
    final outline = Paint()
      ..color = Colors.greenAccent.withValues(alpha: 0.8)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5;
    canvas.drawRect(safe, outline);
  }

  @override
  bool shouldRepaint(covariant _SafeZonePainter oldDelegate) => oldDelegate.safe != safe;
}
