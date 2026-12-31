import 'download_models.dart';

/// Pure parameterized yt-dlp argument builder (`--` always separates flags from URL).
class YtDlpArgsBuilder {
  const YtDlpArgsBuilder();

  List<String> buildDownloadArgs({
    required String url,
    required String outputTemplate,
    required DownloadFormatPreset format,
    String? cookiesFilePath,
    String? ffmpegLocation,
    String? jsRuntimePath,
    bool continuePartial = true,
  }) {
    final args = <String>[
      '--no-playlist',
      '--newline',
      '--progress',
      '--no-warnings',
      if (continuePartial) '--continue' else '--no-continue',
      '--restrict-filenames',
      '--retries',
      '3',
      '--fragment-retries',
      '3',
      '--socket-timeout',
      '20',
      '-o',
      outputTemplate,
    ];

    if (ffmpegLocation != null && ffmpegLocation.isNotEmpty) {
      args.addAll(<String>['--ffmpeg-location', ffmpegLocation]);
    }
    if (jsRuntimePath != null && jsRuntimePath.isNotEmpty) {
      args.addAll(<String>['--js-runtimes', 'quickjs:$jsRuntimePath']);
    }
    if (cookiesFilePath != null && cookiesFilePath.isNotEmpty) {
      args.addAll(<String>['--cookies', cookiesFilePath]);
    }

    if (format.isAudioOnly) {
      args.addAll(<String>[
        '-x',
        '--audio-format',
        'mp3',
        '--audio-quality',
        '${format.audioKbps ?? 192}K',
      ]);
    } else if (format.maxHeight != null) {
      final h = format.maxHeight!;
      args.addAll(<String>[
        '-f',
        'bestvideo[ext=mp4][height<=$h]+bestaudio[ext=m4a]/bestvideo[height<=$h]+bestaudio/best[height<=$h]/best',
        '--merge-output-format',
        'mp4',
      ]);
    } else {
      args.addAll(<String>[
        '-f',
        'bestvideo[ext=mp4]+bestaudio[ext=m4a]/bestvideo+bestaudio/best',
        '--merge-output-format',
        'mp4',
      ]);
    }

    args.addAll(<String>['--', url]);
    return args;
  }

  List<String> buildMetadataArgs({
    required String url,
    String? cookiesFilePath,
    String? jsRuntimePath,
  }) {
    final args = <String>[
      '--no-playlist',
      '--dump-single-json',
      '--skip-download',
      '--no-warnings',
      '--socket-timeout',
      '20',
    ];
    if (jsRuntimePath != null && jsRuntimePath.isNotEmpty) {
      args.addAll(<String>['--js-runtimes', 'quickjs:$jsRuntimePath']);
    }
    if (cookiesFilePath != null && cookiesFilePath.isNotEmpty) {
      args.addAll(<String>['--cookies', cookiesFilePath]);
    }
    args.addAll(<String>['--', url]);
    return args;
  }
}
