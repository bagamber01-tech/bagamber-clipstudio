import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraction over OS-backed credential storage (Android Keystore / Windows Credential Manager).
abstract class SecretStore {
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
}

/// Keys stored securely in OS keystore; never persisted in logs or plain prefs.
abstract final class SecretKeys {
  static const String aiApiKeyPrefix = 'ai_api_key_';
  static const String youtubeCookies = 'youtube_cookies_txt';
  static const String customEndpointToken = 'custom_ai_token';
}

/// Production OS-secured store backed by flutter_secure_storage.
class PlatformSecretStore implements SecretStore {
  PlatformSecretStore([FlutterSecureStorage? storage])
      : _storage = storage ?? const FlutterSecureStorage();

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}

/// In-memory store for deterministic unit/widget testing.
class InMemorySecretStore implements SecretStore {
  final Map<String, String> _data = <String, String>{};

  @override
  Future<String?> read(String key) async => _data[key];

  @override
  Future<void> write(String key, String value) async {
    _data[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    _data.remove(key);
  }
}
