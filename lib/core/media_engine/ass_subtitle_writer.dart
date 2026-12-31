import '../security/filtergraph_escaper.dart';
import 'media_models.dart';

/// Timed subtitle cue produced from VTT/JSON subtitles or STT transcription.
class TimedCaptionCue {
  const TimedCaptionCue({
    required this.startSec,
    required this.endSec,
    required this.text,
  });

  final double startSec;
  final double endSec;
  final String text;
}

/// Writes ASS v4+ subtitles supporting RTL (Urdu/Arabic), Indic (Hindi), and top-boxed hook banners.
class AssSubtitleWriter {
  const AssSubtitleWriter({FiltergraphEscaper? escaper})
      : _escaper = escaper ?? const FiltergraphEscaper();

  final FiltergraphEscaper _escaper;

  /// Generates a complete UTF-8 ASS document with BOM for reliable libass/HarfBuzz shaping.
  String buildAss({
    required List<TimedCaptionCue> cues,
    required CaptionLanguage language,
    required CaptionStylePreset style,
    required CaptionPosition position,
    required int playResX,
    required int playResY,
    String? hookBannerText,
    double hookBannerDurationSec = 3.8,
    HookBannerTheme hookTheme = HookBannerTheme.boldYellow,
  }) {
    final buf = StringBuffer('\uFEFF');
    buf.writeln('[Script Info]');
    buf.writeln('ScriptType: v4.00+');
    buf.writeln('PlayResX: $playResX');
    buf.writeln('PlayResY: $playResY');
    buf.writeln('WrapStyle: 0');
    buf.writeln('ScaledBorderAndShadow: yes');
    buf.writeln();
    buf.writeln('[V4+ Styles]');
    buf.writeln(
      'Format: Name, Fontname, Fontsize, PrimaryColour, SecondaryColour, OutlineColour, '
      'BackColour, Bold, Italic, Underline, StrikeOut, ScaleX, ScaleY, Spacing, Angle, '
      'BorderStyle, Outline, Shadow, Alignment, MarginL, MarginR, MarginV, Encoding',
    );
    final capPrimary = _captionPrimaryColor(style);
    final capAlign = position == CaptionPosition.center ? 5 : 2;
    final capMarginV = position == CaptionPosition.center ? 0 : (playResY * 0.21).round();
    buf.writeln(
      'Style: Caption,${language.fontFamily},${(playResY * 0.036).round()},'
      '$capPrimary,&H0000FFFF,&H00000000,&H80000000,-1,0,0,0,100,100,0,0,'
      '1,4,2,$capAlign,64,64,$capMarginV,1',
    );
    final (hookPrimary, hookBg) = _hookColors(hookTheme);
    buf.writeln(
      'Style: HookBanner,${language.fontFamily},${(playResY * 0.032).round()},'
      '$hookPrimary,&H00000000,$hookBg,$hookBg,-1,0,0,0,100,100,0,0,'
      '3,18,0,8,72,72,${(playResY * 0.09).round()},1',
    );
    buf.writeln();
    buf.writeln('[Events]');
    buf.writeln(
      'Format: Layer, Start, End, Style, Name, MarginL, MarginR, MarginV, Effect, Text',
    );

    if (hookBannerText != null && hookBannerText.trim().isNotEmpty) {
      final hasRtlChars = RegExp(r'[\u0600-\u06FF\u0750-\u077F\u08A0-\u08FF]').hasMatch(hookBannerText);
      final wrapped = _escaper.wrapRtlIfNeeded(hookBannerText.trim(), isRtl: hasRtlChars);
      final safe = _escaper.escapeAssText(wrapped);
      buf.writeln(
        'Dialogue: 2,0:00:00.00,${_fmtAssTime(hookBannerDurationSec)},HookBanner,,0,0,0,,$safe',
      );
    }

    for (final cue in cues) {
      final text = cue.text.trim();
      if (text.isEmpty || cue.endSec <= cue.startSec) continue;
      final wrapped = _escaper.wrapRtlIfNeeded(text, isRtl: language.isRtl);
      final safe = _escaper.escapeAssText(wrapped);
      buf.writeln(
        'Dialogue: 1,${_fmtAssTime(cue.startSec)},${_fmtAssTime(cue.endSec)},Caption,,0,0,0,,$safe',
      );
    }
    return buf.toString();
  }

  /// Generates a standard .SRT sidecar string for upload/accessibility.
  String buildSrt(List<TimedCaptionCue> cues) {
    final buf = StringBuffer();
    var idx = 1;
    for (final cue in cues) {
      if (cue.text.trim().isEmpty || cue.endSec <= cue.startSec) continue;
      buf.writeln(idx++);
      buf.writeln('${_fmtSrtTime(cue.startSec)} --> ${_fmtSrtTime(cue.endSec)}');
      buf.writeln(cue.text.trim());
      buf.writeln();
    }
    return buf.toString();
  }

  String _captionPrimaryColor(CaptionStylePreset style) => switch (style) {
        CaptionStylePreset.boldYellow => '&H0000EAFF',
        CaptionStylePreset.cleanWhite => '&H00FFFFFF',
        CaptionStylePreset.neonCyan => '&H00FFF000',
      };

  (String, String) _hookColors(HookBannerTheme theme) => switch (theme) {
        HookBannerTheme.boldYellow => ('&H00000000', '&H0000D5FF'),
        HookBannerTheme.darkPill => ('&H00FFFFFF', '&H330D111A'),
        HookBannerTheme.redAlert => ('&H00FFFFFF', '&H002626DC'),
        HookBannerTheme.cleanWhite => ('&H00111827', '&H00FFFFFF'),
      };

  String _fmtAssTime(double sec) {
    final totalCs = (sec.clamp(0, 359999) * 100).round();
    final h = totalCs ~/ 360000;
    final m = (totalCs % 360000) ~/ 6000;
    final s = (totalCs % 6000) ~/ 100;
    final cs = totalCs % 100;
    return '$h:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}.${cs.toString().padLeft(2, '0')}';
  }

  String _fmtSrtTime(double sec) {
    final totalMs = (sec.clamp(0, 359999) * 1000).round();
    final h = totalMs ~/ 3600000;
    final m = (totalMs % 3600000) ~/ 60000;
    final s = (totalMs % 60000) ~/ 1000;
    final ms = totalMs % 1000;
    return '${h.toString().padLeft(2, '0')}:${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')},${ms.toString().padLeft(3, '0')}';
  }
}
