import 'dart:convert';

import 'package:bagamber_clipstudio/core/ai_studio/ai_models.dart';
import 'package:bagamber_clipstudio/core/ai_studio/caption_generator.dart';
import 'package:bagamber_clipstudio/core/ai_studio/stt_provider.dart';
import 'package:bagamber_clipstudio/core/media_engine/ass_subtitle_writer.dart';
import 'package:bagamber_clipstudio/core/media_engine/media_models.dart';
import 'package:bagamber_clipstudio/core/updater/update_checker.dart';
import 'package:bagamber_clipstudio/core/updater/update_models.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('CaptionGenerator explains explicitly when offline with no subtitles', () async {
    const generator = CaptionGenerator(sttProvider: UnconfiguredSttProvider());
    final res = await generator.resolveCaptions(
      hasAudioTrack: true,
      existingSubtitleCues: const <TimedCaptionCue>[],
      extractedAudioPath: '/tmp/audio.mp3',
      language: CaptionLanguage.english,
    );
    expect(res.isAvailable, isFalse);
    expect(res.unavailableReason, CaptionsUnavailableReason.noSubtitlesOrSttProvider);
    expect(res.userMessage, contains('STT provider'));
  });

  test('CaptionGenerator uses existing subtitles without requiring STT', () async {
    const generator = CaptionGenerator(sttProvider: UnconfiguredSttProvider());
    final res = await generator.resolveCaptions(
      hasAudioTrack: true,
      existingSubtitleCues: const <TimedCaptionCue>[
        TimedCaptionCue(startSec: 0, endSec: 2, text: 'Hello'),
      ],
      extractedAudioPath: null,
      language: CaptionLanguage.english,
    );
    expect(res.isAvailable, isTrue);
    expect(res.cues.single.text, 'Hello');
  });

  test('UpdateChecker is gracefully disabled when endpoint is blank', () async {
    final checker = UpdateChecker();
    final res = await checker.check(
      currentVersion: '1.0.0',
      configuredManifestUrl: '',
    );
    expect(res.status, UpdateStatus.disabled);
    expect(compareSemver('1.2.0', '1.1.9'), greaterThan(0));
    expect(compareSemver('v1.0.3', '1.0.2'), greaterThan(0));
  });

  test('ReleaseManifest parses GitHub Releases API JSON with asset hint and fallback', () {
    final payload = <String, Object?>{
      'tag_name': 'v1.0.3',
      'html_url': 'https://github.com/example/repo/releases/tag/v1.0.3',
      'body': 'Bug fixes',
      'assets': <Object?>[
        <String, Object?>{
          'name': 'BagamberClipStudio-Android-arm64-v8a.apk',
          'browser_download_url': 'https://github.com/example/repo/releases/download/v1.0.3/app.apk',
        },
        <String, Object?>{
          'name': 'BagamberClipStudio-Windows-x64-Portable.zip',
          'browser_download_url': 'https://github.com/example/repo/releases/download/v1.0.3/win.zip',
        },
      ],
    };
    final android = ReleaseManifest.tryParse(payload, preferredAssetHint: 'arm64-v8a.apk');
    expect(android, isNotNull);
    expect(android!.version, '1.0.3');
    expect(android.downloadUrl, endsWith('/app.apk'));

    final win = ReleaseManifest.tryParse(payload, preferredAssetHint: 'Windows-x64-Portable.zip');
    expect(win!.downloadUrl, endsWith('/win.zip'));

    final fallback = ReleaseManifest.tryParse(payload, preferredAssetHint: 'macos.dmg');
    expect(fallback!.downloadUrl, 'https://github.com/example/repo/releases/tag/v1.0.3');
  });

  test('UpdateChecker sends GitHub headers and detects available update', () async {
    String? seenUserAgent;
    String? seenAccept;
    final mockClient = MockClient((req) async {
      seenUserAgent = req.headers['User-Agent'];
      seenAccept = req.headers['Accept'];
      return http.Response(
        jsonEncode(<String, Object?>{
          'tag_name': 'v1.2.0',
          'html_url': 'https://github.com/example/repo/releases/tag/v1.2.0',
          'assets': <Object?>[
            <String, Object?>{
              'name': 'BagamberClipStudio-Android-arm64-v8a.apk',
              'browser_download_url': 'https://github.com/example/repo/releases/download/v1.2.0/app.apk',
            },
          ],
        }),
        200,
      );
    });
    final checker = UpdateChecker(client: mockClient);
    final res = await checker.check(
      currentVersion: '1.0.2',
      configuredManifestUrl: 'https://api.github.com/repos/example/repo/releases/latest',
      preferredAssetHint: 'arm64-v8a.apk',
    );
    expect(seenUserAgent, 'BagamberClipStudio');
    expect(seenAccept, contains('application/vnd.github+json'));
    expect(res.status, UpdateStatus.updateAvailable);
    expect(res.manifest?.version, '1.2.0');
    expect(res.manifest?.downloadUrl, endsWith('/app.apk'));
  });
}
