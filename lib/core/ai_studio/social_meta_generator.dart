import 'dart:convert';

import 'provider_llm.dart';

/// Generated ready-to-post viral caption & niche hashtags bundle.
class SocialMetaBundle {
  const SocialMetaBundle({
    required this.title,
    required this.caption,
    required this.hashtags,
  });

  final String title;
  final String caption;
  final List<String> hashtags;

  String toClipboardText() => '$title\n\n$caption\n\n${hashtags.join(' ')}'.trim();

  Map<String, Object?> toJson() => <String, Object?>{
        'title': title,
        'caption': caption,
        'hashtags': hashtags,
      };
}

class SocialMetaGenerator {
  const SocialMetaGenerator();

  Future<SocialMetaBundle> generate({
    required String clipTitle,
    required String hookBannerText,
    required LlmClient llm,
  }) async {
    if (llm.isConfigured) {
      final prompt =
          'Write a viral short-form post for "$clipTitle" (hook: "$hookBannerText"). '
          'Return ONLY JSON: {"title":"...","caption":"...","hashtags":["#shorts","#reels","#viral"]}';
      final raw = await llm.complete(prompt, timeout: const Duration(seconds: 20));
      if (raw != null) {
        final cleaned = raw.replaceAll('```json', '').replaceAll('```', '').trim();
        final s = cleaned.indexOf('{');
        final e = cleaned.lastIndexOf('}');
        if (s >= 0 && e > s) {
          try {
            final map = jsonDecode(cleaned.substring(s, e + 1));
            if (map is Map<String, Object?>) {
              final rawTags = map['hashtags'];
              return SocialMetaBundle(
                title: ((map['title'] as String?) ?? clipTitle).trim(),
                caption: ((map['caption'] as String?) ?? hookBannerText).trim(),
                hashtags: rawTags is List
                    ? rawTags.whereType<String>().toList()
                    : const <String>['#shorts', '#reels', '#viral'],
              );
            }
          } catch (_) {
            // Fall through to clean offline bundle.
          }
        }
      }
    }
    final cleanTitle = clipTitle.trim().isEmpty ? 'Must-Watch Clip' : clipTitle.trim();
    final cleanHook = hookBannerText.trim().isEmpty ? cleanTitle : hookBannerText.trim();
    return SocialMetaBundle(
      title: cleanTitle,
      caption: '$cleanHook — Watch until the end and share with someone who needs this!',
      hashtags: const <String>['#shorts', '#reels', '#tiktok', '#viral', '#creator'],
    );
  }
}
