import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/ai_studio/face_tracker.dart';
import '../core/ai_studio/hook_finder.dart';
import '../core/ai_studio/social_meta_generator.dart';
import '../core/ai_studio/transcript_provider.dart';
import '../core/downloader/metadata_fetcher.dart';
import '../core/downloader/queue_repository.dart';
import '../core/media_engine/render_executor.dart';
import '../core/security/engine_runtime.dart';
import '../core/security/redacted_logger.dart';
import '../core/security/secret_store.dart';
import '../core/security/url_validator.dart';
import '../core/storage/library_scanner.dart';
import '../core/storage/storage_paths.dart';
import '../core/updater/update_checker.dart';

final loggerProvider = Provider<RedactedLogger>((_) => RedactedLogger());
final urlValidatorProvider = Provider<UrlValidator>((_) => const UrlValidator());
final storagePathsProvider = Provider<StoragePaths>((_) => const StoragePaths());
final secretStoreProvider = Provider<SecretStore>((_) => PlatformSecretStore());
final engineRuntimeProvider = Provider<EngineRuntime>((_) => EngineRuntime());
final queueRepositoryProvider = Provider<QueueRepository>((_) => QueueRepository());
final libraryScannerProvider = Provider<LibraryScanner>(
  (ref) => LibraryScanner(storagePaths: ref.watch(storagePathsProvider)),
);
final metadataFetcherProvider = Provider<MetadataFetcher>(
  (ref) => MetadataFetcher(runtime: ref.watch(engineRuntimeProvider)),
);
final renderExecutorProvider = Provider<RenderExecutor>(
  (ref) => RenderExecutor(
    runtime: ref.watch(engineRuntimeProvider),
    storagePaths: ref.watch(storagePathsProvider),
  ),
);
final transcriptProviderRef = Provider<TranscriptProvider>((_) => TranscriptProvider());
final hookFinderProvider = Provider<HookFinder>((_) => const HookFinder());
final socialMetaGeneratorProvider = Provider<SocialMetaGenerator>(
  (_) => const SocialMetaGenerator(),
);
final faceTrackerProvider = Provider<FaceTracker>((_) => FaceTracker());
final updateCheckerProvider = Provider<UpdateChecker>((_) => UpdateChecker());
