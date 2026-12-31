import 'package:bagamber_clipstudio/core/ai_studio/hook_cue_snapper.dart';
import 'package:bagamber_clipstudio/core/ai_studio/hook_offline_fallback.dart';
import 'package:bagamber_clipstudio/core/ai_studio/llm_json_parser.dart';
import 'package:bagamber_clipstudio/core/ai_studio/provider_llm.dart';
import 'package:bagamber_clipstudio/core/ai_studio/ai_models.dart';
import 'package:bagamber_clipstudio/core/ai_studio/social_meta_generator.dart';
import 'package:bagamber_clipstudio/core/ai_studio/stt_providers_impl.dart';
import 'package:bagamber_clipstudio/core/ai_studio/transcript_provider.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('TranscriptProvider parses WebVTT and YouTube json3 cleanly', () {
    final tp = TranscriptProvider();
    const vtt = '''
WEBVTT

00:00:01.000 --> 00:00:03.500 align:start
<c>First line</c>

00:00:04.000 --> 00:00:06.000
Second line
''';
    final cues = tp.parseVtt(vtt);
    expect(cues.length, 2);
    expect(cues.first.text, 'First line');
    expect(cues.first.startSec, closeTo(1.0, 0.001));

    const json3 = '{"events":[{"tStartMs":2000,"dDurationMs":3000,"segs":[{"utf8":"Hello "},{"utf8":"World"}]}]}';
    final jCues = tp.parseJson3(json3);
    expect(jCues.single.text, 'Hello World');
    expect(jCues.single.endSec, closeTo(5.0, 0.001));
  });

  test('WhisperSttProvider parses verbose_json segments safely', () {
    final cues = WhisperSttProvider.parseVerboseJsonSegments(
      '{"segments":[{"start":0.5,"end":2.8,"text":" Assalam o Alaikum "}]}',
    );
    expect(cues.single.text, 'Assalam o Alaikum');
    expect(cues.single.startSec, 0.5);
  });

  test('LlmJsonParser strips code fences, clamps bounds, and HookCueSnapper snaps cues', () {
    const raw = '''
```json
[{"start":2.2,"end":64.8,"title":"Big Secret","score":95,"reason":"Strong hook","banner":"WAIT","caption":"Cap","hashtags":["#shorts"]}]
```
''';
    final parsed = const LlmJsonParser().parseHooks(raw, maxDurationSec: 120);
    expect(parsed.single.score, 95);
    final vtt = TranscriptProvider().parseVtt(
      '00:00:01.000 --> 00:00:04.000\nIntro\n\n00:00:60.000 --> 00:01:05.000\nEnd\n',
    );
    final snapped = const HookCueSnapper().snapAll(parsed, vtt);
    expect(snapped.single.startSec, closeTo(1.0, 0.001));
    expect(snapped.single.endSec, closeTo(65.0, 0.001));
  });

  test('HookOfflineFallback & SocialMetaGenerator work offline with zero key', () async {
    final fallback = const HookOfflineFallback().generate(
      totalDurationSec: 240,
      targetLengthSec: 65,
      count: 3,
      cues: const [],
    );
    expect(fallback.length, 3);
    expect(fallback.first.durationSec, closeTo(65, 1));

    final llm = LlmClient(providerId: AiProviderId.offlineHeuristic, apiKey: '');
    final meta = await const SocialMetaGenerator().generate(
      clipTitle: 'Focus Hack',
      hookBannerText: 'Stop wasting time',
      llm: llm,
    );
    expect(meta.toClipboardText(), contains('#shorts'));
  });
}
