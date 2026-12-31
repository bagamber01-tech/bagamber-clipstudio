import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../media_engine/ass_subtitle_writer.dart';
import '../media_engine/media_models.dart';
import '../security/url_validator.dart';
import 'ai_models.dart';
import 'stt_provider.dart';

/// BYOK Whisper-compatible STT adapter supporting Groq Whisper, OpenAI Whisper,
/// and custom HTTPS OpenAI-compatible audio transcription endpoints.
class WhisperSttProvider implements SttProvider {
  WhisperSttProvider({
    required this.providerId,
    required this.apiKey,
    required this.endpointUrl,
    required this.model,
    http.Client? client,
    UrlValidator? validator,
    this.allowLocalHttp = false,
  })  : _client = client ?? http.Client(),
        _validator = validator ?? const UrlValidator();

  @override
  final AiProviderId providerId;
  final String apiKey;
  final String endpointUrl;
  final String model;
  final bool allowLocalHttp;
  final http.Client _client;
  final UrlValidator _validator;

  @override
  bool get isConfigured =>
      apiKey.trim().isNotEmpty &&
      _validator
          .validateHttpsEndpoint(endpointUrl, allowLocalHttp: allowLocalHttp)
          .isValid;

  @override
  Future<SttTranscriptionResult> transcribe({
    required String audioFilePath,
    required CaptionLanguage language,
    Duration timeout = const Duration(minutes: 3),
  }) async {
    if (!isConfigured) {
      return const SttTranscriptionResult.unconfigured(
        'STT provider key or HTTPS endpoint is not configured in Settings.',
      );
    }
    final file = File(audioFilePath);
    if (!await file.exists()) {
      return const SttTranscriptionResult.failure('Extracted audio file missing.');
    }
    try {
      final uri = Uri.parse(endpointUrl.trim());
      final req = http.MultipartRequest('POST', uri)
        ..headers['Authorization'] = 'Bearer ${apiKey.trim()}'
        ..fields['model'] = model
        ..fields['response_format'] = 'verbose_json'
        ..fields['language'] = language == CaptionLanguage.romanUrdu ? 'ur' : language.code
        ..files.add(await http.MultipartFile.fromPath('file', file.path));
      final streamed = await _client.send(req).timeout(timeout);
      final resp = await http.Response.fromStream(streamed);
      if (resp.statusCode != 200) {
        return SttTranscriptionResult.failure(
          'STT request failed (HTTP ${resp.statusCode}). Check API key or quota.',
        );
      }
      final cues = parseVerboseJsonSegments(utf8.decode(resp.bodyBytes, allowMalformed: true));
      if (cues.isEmpty) {
        return const SttTranscriptionResult.failure('No speech segments returned by STT.');
      }
      return SttTranscriptionResult.success(cues);
    } catch (_) {
      return const SttTranscriptionResult.failure('Unable to reach STT endpoint.');
    }
  }

  /// Parses Whisper verbose_json `segments` into [TimedCaptionCue] entries.
  static List<TimedCaptionCue> parseVerboseJsonSegments(String body) {
    try {
      final decoded = jsonDecode(body);
      if (decoded is! Map<String, Object?>) return const <TimedCaptionCue>[];
      final segs = decoded['segments'];
      if (segs is! List) return const <TimedCaptionCue>[];
      final cues = <TimedCaptionCue>[];
      for (final item in segs) {
        if (item is! Map<String, Object?>) continue;
        final start = (item['start'] as num?)?.toDouble() ?? 0;
        final end = (item['end'] as num?)?.toDouble() ?? 0;
        final text = ((item['text'] as String?) ?? '').trim();
        if (text.isNotEmpty && end > start) {
          cues.add(TimedCaptionCue(startSec: start, endSec: end, text: text));
        }
      }
      return cues;
    } catch (_) {
      return const <TimedCaptionCue>[];
    }
  }
}

/// BYOK Gemini multimodal audio STT adapter using inline base64 audio bytes.
class GeminiAudioSttProvider implements SttProvider {
  GeminiAudioSttProvider({
    required this.apiKey,
    this.model = 'gemini-2.0-flash',
    http.Client? client,
  }) : _client = client ?? http.Client();

  final String apiKey;
  final String model;
  final http.Client _client;

  @override
  AiProviderId get providerId => AiProviderId.gemini;

  @override
  bool get isConfigured => apiKey.trim().isNotEmpty;

  @override
  Future<SttTranscriptionResult> transcribe({
    required String audioFilePath,
    required CaptionLanguage language,
    Duration timeout = const Duration(minutes: 3),
  }) async {
    if (!isConfigured) {
      return const SttTranscriptionResult.unconfigured(
        'Gemini API key is not configured in Settings.',
      );
    }
    final file = File(audioFilePath);
    if (!await file.exists()) {
      return const SttTranscriptionResult.failure('Extracted audio file missing.');
    }
    final size = await file.length();
    if (size > 18 * 1024 * 1024) {
      return const SttTranscriptionResult.failure(
        'Audio exceeds 18 MB inline limit. Trim clip length or use Groq/OpenAI Whisper.',
      );
    }
    try {
      final b64 = base64Encode(await file.readAsBytes());
      final uri = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/$model:generateContent',
      );
      final body = jsonEncode(<String, Object?>{
        'contents': <Object?>[
          <String, Object?>{
            'parts': <Object?>[
              <String, Object?>{
                'text':
                    'Transcribe speech in ${language.label}. Return ONLY JSON: '
                    '{"segments":[{"start":0.0,"end":2.5,"text":"..."}]}',
              },
              <String, Object?>{
                'inline_data': <String, Object?>{
                  'mime_type': 'audio/mp3',
                  'data': b64,
                },
              },
            ],
          },
        ],
      });
      final resp = await _client
          .post(
            uri,
            headers: <String, String>{
              'Content-Type': 'application/json',
              'x-goog-api-key': apiKey.trim(),
            },
            body: body,
          )
          .timeout(timeout);
      if (resp.statusCode != 200) {
        return SttTranscriptionResult.failure(
          'Gemini audio request failed (HTTP ${resp.statusCode}).',
        );
      }
      final parsed = jsonDecode(resp.body);
      final text = _extractGeminiText(parsed);
      final cleaned = text.replaceAll(RegExp(r'^```json\s*|\s*```$'), '').trim();
      final cues = WhisperSttProvider.parseVerboseJsonSegments(cleaned);
      if (cues.isEmpty) {
        return const SttTranscriptionResult.failure('Gemini returned no timed segments.');
      }
      return SttTranscriptionResult.success(cues);
    } catch (_) {
      return const SttTranscriptionResult.failure('Unable to reach Gemini STT endpoint.');
    }
  }

  String _extractGeminiText(Object? decoded) {
    if (decoded is! Map<String, Object?>) return '';
    final cands = decoded['candidates'];
    if (cands is! List || cands.isEmpty) return '';
    final first = cands.first;
    if (first is! Map<String, Object?>) return '';
    final content = first['content'];
    if (content is! Map<String, Object?>) return '';
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) return '';
    final part = parts.first;
    return part is Map<String, Object?> ? ((part['text'] as String?) ?? '') : '';
  }
}
