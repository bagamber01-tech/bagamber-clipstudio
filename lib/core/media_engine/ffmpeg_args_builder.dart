import 'filtergraph_builder.dart';
import 'media_models.dart';
import 'platform_presets.dart';

/// Builds complete parameterized FFmpeg arg arrays with pre-roll PTS seek & platform presets.
class FfmpegArgsBuilder {
  const FfmpegArgsBuilder({FiltergraphBuilder? filtergraphBuilder})
      : _fg = filtergraphBuilder ?? const FiltergraphBuilder();

  final FiltergraphBuilder _fg;

  List<String> buildProbeArgs(String inputPath) => <String>[
        '-v',
        'quiet',
        '-print_format',
        'json',
        '-show_format',
        '-show_streams',
        inputPath,
      ];

  List<String> buildAudioExtractArgs({
    required String inputPath,
    required String outputMp3Path,
    double startSec = 0,
    double? durationSec,
  }) {
    final args = <String>['-y', '-hide_banner', '-loglevel', 'error'];
    if (startSec > 0) args.addAll(<String>['-ss', startSec.toStringAsFixed(3)]);
    args.addAll(<String>['-i', inputPath]);
    if (durationSec != null && durationSec > 0) {
      args.addAll(<String>['-t', durationSec.toStringAsFixed(3)]);
    }
    args.addAll(<String>[
      '-vn',
      '-ac',
      '1',
      '-ar',
      '16000',
      '-c:a',
      'libmp3lame',
      '-b:a',
      '48k',
      outputMp3Path,
    ]);
    return args;
  }

  List<String> buildRenderArgs(ClipRenderConfig cfg) {
    final preset = PlatformPresets.byId(cfg.platformPreset);
    final graph = _fg.build(cfg);
    final seekStart = (cfg.startSec + cfg.probe.startTimeSec).clamp(0.0, 36000.0);
    final targetFps = cfg.probe.fps.clamp(24.0, preset.maxFps.toDouble()).round();

    final args = <String>[
      '-y',
      '-hide_banner',
      '-nostats',
      '-progress',
      'pipe:1',
      '-ss',
      seekStart.toStringAsFixed(3),
      '-t',
      cfg.clipDurationSec.toStringAsFixed(3),
      '-i',
      cfg.inputPath,
      ...graph.extraInputs,
      '-filter_complex',
      graph.filterComplex,
      '-map',
      '[${graph.videoOutLabel}]',
    ];

    if (graph.audioOutLabel != null) {
      args.addAll(<String>[
        '-map',
        '[${graph.audioOutLabel}]',
        '-c:a',
        'aac',
        '-b:a',
        '${preset.audioBitrateKbps}k',
        '-ar',
        '48000',
      ]);
    }

    args.addAll(<String>[
      '-c:v',
      'libx264',
      '-preset',
      'veryfast',
      '-crf',
      '${preset.crf}',
      '-maxrate',
      '${preset.maxBitrateKbps}k',
      '-bufsize',
      '${preset.maxBitrateKbps * 2}k',
      '-r',
      '$targetFps',
      '-pix_fmt',
      'yuv420p',
      '-movflags',
      '+faststart',
      cfg.outputPath,
    ]);
    return args;
  }

  /// Parses FFmpeg `-progress pipe:1` output (`out_time_us=...`) into 0..1 progress.
  double? parseProgressLine(String line, double expectedDurationSec) {
    if (expectedDurationSec <= 0) return null;
    if (!line.startsWith('out_time_us=')) return null;
    final rawUs = int.tryParse(line.substring('out_time_us='.length).trim());
    if (rawUs == null) return null;
    return (rawUs / (expectedDurationSec * 1000000.0)).clamp(0.0, 1.0);
  }
}
