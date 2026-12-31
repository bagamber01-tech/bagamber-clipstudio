import 'dart:convert';

import 'package:http/http.dart' as http;

import '../security/url_validator.dart';
import 'ai_models.dart';

/// Unified BYOK HTTPS text-completion adapter (Gemini, OpenAI, Groq, Custom HTTPS).
class LlmClient {
  LlmClient({
    required this.providerId,
    required this.apiKey,
    this.customBaseUrl = '',
    this.model,
    this.allowLocalHttp = false,
    http.Client? client,
    UrlValidator? validator,
  })  : _client = client ?? http.Client(),
        _validator = validator ?? const UrlValidator();

  final AiProviderId providerId;
  final String apiKey;
  final String customBaseUrl;
  final String? model;
  final bool allowLocalHttp;
  final http.Client _client;
  final UrlValidator _validator;

  bool get isConfigured =>
      providerId != AiProviderId.offlineHeuristic && apiKey.trim().isNotEmpty;

  Future<String?> complete(
    String prompt, {
    Duration timeout = const Duration(seconds: 45),
  }) async {
    if (!isConfigured) return null;
    try {
      if (providerId == AiProviderId.gemini) {
        return await _callGemini(prompt, timeout);
      }
      return await _callOpenAiCompatible(prompt, timeout);
    } catch (_) {
      return null;
    }
  }

  Future<String?> _callGemini(String prompt, Duration timeout) async {
    final m = model ?? 'gemini-2.0-flash';
    final uri = Uri.https(
      'generativelanguage.googleapis.com',
      '/v1beta/models/$m:generateContent',
    );
    final resp = await _client
        .post(
          uri,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'x-goog-api-key': apiKey.trim(),
          },
          body: jsonEncode(<String, Object?>{
            'contents': <Object?>[
              <String, Object?>{
                'parts': <Object?>[
                  <String, Object?>{'text': prompt},
                ],
              },
            ],
          }),
        )
        .timeout(timeout);
    if (resp.statusCode != 200) return null;
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, Object?>) return null;
    final cands = decoded['candidates'];
    if (cands is! List || cands.isEmpty) return null;
    final content = (cands.first as Map<String, Object?>)['content'];
    if (content is! Map<String, Object?>) return null;
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty) return null;
    return (parts.first as Map<String, Object?>)['text'] as String?;
  }

  Future<String?> _callOpenAiCompatible(String prompt, Duration timeout) async {
    final base = switch (providerId) {
      AiProviderId.openai => 'https://api.openai.com/v1/chat/completions',
      AiProviderId.groq => 'https://api.groq.com/openai/v1/chat/completions',
      _ => customBaseUrl.trim(),
    };
    final check = _validator.validateHttpsEndpoint(base, allowLocalHttp: allowLocalHttp);
    if (!check.isValid) return null;
    final m = model ??
        switch (providerId) {
          AiProviderId.groq => 'llama-3.3-70b-versatile',
          _ => 'gpt-4o-mini',
        };
    final resp = await _client
        .post(
          check.uri!,
          headers: <String, String>{
            'Content-Type': 'application/json',
            'Authorization': 'Bearer ${apiKey.trim()}',
          },
          body: jsonEncode(<String, Object?>{
            'model': m,
            'messages': <Object?>[
              <String, Object?>{'role': 'user', 'content': prompt},
            ],
            'temperature': 0.5,
          }),
        )
        .timeout(timeout);
    if (resp.statusCode != 200) return null;
    final decoded = jsonDecode(resp.body);
    if (decoded is! Map<String, Object?>) return null;
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty) return null;
    final msg = (choices.first as Map<String, Object?>)['message'];
    return msg is Map<String, Object?> ? msg['content'] as String? : null;
  }
}
