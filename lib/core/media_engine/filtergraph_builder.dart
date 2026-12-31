import '../security/filtergraph_escaper.dart';
import 'media_models.dart';
import 'overlay_builder.dart';

/// Immutable output produced by FiltergraphBuilder.
class BuiltFiltergraph {
  const BuiltFiltergraph({
    required this.extraInputs,
    required this.filterComplex,
    required this.videoOutLabel,
    required this.audioOutLabel,
  });

  final List<String> extraInputs;
  final String filterComplex;
  final String videoOutLabel;
  final String? audioOutLabel;
}

/// Composes isolated immutable stages into a single deterministic -filter_complex string.
class FiltergraphBuilder {
  const FiltergraphBuilder({
    OverlayFilterBuilder? overlays,
    FiltergraphEscaper? escaper,
  })  : _overlays = overlays ?? const OverlayFilterBuilder(),
        _escaper = escaper ?? const FiltergraphEscaper();

  final OverlayFilterBuilder _overlays;
  final FiltergraphEscaper _escaper;

  BuiltFiltergraph build(ClipRenderConfig cfg) {
    final chains = <String>[];
    final extraInputs = <String>[];
    var nextInputIdx = 1;
    final w = cfg.aspect.width;
    final h = cfg.aspect.height;

    int? splitInputIdx;
    if (cfg.cropFocus == CropFocusMode.splitScreen && cfg.splitScreen != null) {
      splitInputIdx = nextInputIdx++;
      extraInputs.addAll(<String>['-stream_loop', '-1', '-i', cfg.splitScreen!.backgroundVideoPath]);
    }
    int? hookInputIdx;
    if (cfg.hookBannerPngPath != null && cfg.hookBannerPngPath!.isNotEmpty) {
      hookInputIdx = nextInputIdx++;
      extraInputs.addAll(<String>['-i', cfg.hookBannerPngPath!]);
    }
    int? wmInputIdx;
    if (cfg.watermarkPngPath != null && cfg.watermarkPngPath!.isNotEmpty) {
      wmInputIdx = nextInputIdx++;
      extraInputs.addAll(<String>['-i', cfg.watermarkPngPath!]);
    }

    var currentV = 'v_base';
    chains.add(_buildReframeStage(cfg, w, h, splitInputIdx, currentV));

    if (hookInputIdx != null) {
      final (c, out) = _overlays.buildHookBannerOverlay(
        baseLabel: currentV,
        hookInputIndex: hookInputIdx,
        canvasWidth: w,
        canvasHeight: h,
        durationSec: cfg.hookBannerDurationSec,
        outLabel: 'v_hook',
      );
      chains.add(c);
      currentV = out;
    }

    if (wmInputIdx != null) {
      final (c, out) = _overlays.buildWatermarkOverlay(
        baseLabel: currentV,
        wmInputIndex: wmInputIdx,
        canvasWidth: w,
        position: cfg.watermarkPosition,
        opacity: cfg.watermarkOpacity,
        scaleFraction: cfg.watermarkScaleFraction,
        outLabel: 'v_wm',
      );
      chains.add(c);
      currentV = out;
    }

    if (cfg.assSubtitlePath != null && cfg.assSubtitlePath!.isNotEmpty) {
      final assEsc = _escaper.escapeFilterPath(cfg.assSubtitlePath!);
      final fDir = cfg.fontsDir;
      final fontsOpt = (fDir != null && fDir.isNotEmpty)
          ? ":fontsdir='${_escaper.escapeFilterPath(fDir)}'"
          : '';
      chains.add("[$currentV]subtitles='$assEsc'$fontsOpt[v_sub]");
      currentV = 'v_sub';
    }

    String? outA;
    if (cfg.probe.hasAudio) {
      final split = cfg.splitScreen;
      if (splitInputIdx != null && split != null && split.bgAudioGain > 0.01) {
        final mg = split.mainAudioGain.clamp(0.0, 2.0).toStringAsFixed(2);
        final bg = split.bgAudioGain.clamp(0.0, 1.0).toStringAsFixed(2);
        chains.add(
          '[0:a]volume=$mg[a_m];[$splitInputIdx:a]volume=$bg[a_b];'
          '[a_m][a_b]amix=inputs=2:duration=first:dropout_transition=2,loudnorm=I=-16:TP=-1.5:LRA=11[a_out]',
        );
      } else {
        chains.add('[0:a]loudnorm=I=-16:TP=-1.5:LRA=11[a_out]');
      }
      outA = 'a_out';
    }

    return BuiltFiltergraph(
      extraInputs: extraInputs,
      filterComplex: chains.join(';'),
      videoOutLabel: currentV,
      audioOutLabel: outA,
    );
  }

  String _buildReframeStage(
    ClipRenderConfig cfg,
    int w,
    int h,
    int? splitIdx,
    String outLabel,
  ) {
    if (splitIdx != null && cfg.splitScreen != null) {
      final frac = cfg.splitScreen!.mainFraction.clamp(0.35, 0.70);
      final mainH = ((h * frac).round() ~/ 2) * 2;
      final bgH = h - mainH;
      final top = cfg.splitScreen!.mainOnTop ? '[sp_m][sp_b]' : '[sp_b][sp_m]';
      return '[0:v]scale=$w:$mainH:force_original_aspect_ratio=increase,crop=$w:$mainH,setsar=1[sp_m];'
          '[$splitIdx:v]scale=$w:$bgH:force_original_aspect_ratio=increase,crop=$w:$bgH,setsar=1[sp_b];'
          '${top}vstack=inputs=2[$outLabel]';
    }
    if (cfg.cropFocus == CropFocusMode.blurFit) {
      return '[0:v]split=2[bf_bg][bf_fg];'
          '[bf_bg]scale=$w:$h:force_original_aspect_ratio=increase,crop=$w:$h,boxblur=20:5[bf_bg_b];'
          '[bf_fg]scale=$w:$h:force_original_aspect_ratio=decrease[bf_fg_s];'
          '[bf_bg_b][bf_fg_s]overlay=(W-w)/2:(H-h)/2,setsar=1[$outLabel]';
    }
    final xExpr = switch (cfg.cropFocus) {
      CropFocusMode.left => '0',
      CropFocusMode.right => 'iw-$w',
      CropFocusMode.autoFace =>
        (cfg.autoFaceCropXExpr != null && cfg.autoFaceCropXExpr!.isNotEmpty)
            ? cfg.autoFaceCropXExpr!
            : '(iw-$w)/2',
      _ => '(iw-$w)/2',
    };
    return '[0:v]scale=$w:$h:force_original_aspect_ratio=increase,crop=$w:$h:$xExpr:(ih-$h)/2,setsar=1[$outLabel]';
  }
}
