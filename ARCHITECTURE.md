# Bagamber ClipStudio — System Architecture (`ARCHITECTURE.md`)

**Brand Name:** Bagamber ClipStudio  
**Targets:** Android (`arm64-v8a`, `armeabi-v7a`, API 24–34+) & Windows Desktop (`x64`, Windows 10/11)  
**Core Rule:** Strict modular isolation (**max 300 lines per source file**), typed contracts end-to-end, zero business logic or subprocess execution in UI components, zero command injection.

---

## 1. Tech Stack Decision

| Candidate | Pros | Cons | Verdict |
| --- | --- | --- | --- |
| **Flutter 3.50+ (Dart 3) + Native Platform Adapters (Kotlin + Windows Runner)** | Single strongly-typed codebase for `core/`, `state/`, and `ui/`; sound null safety + sealed classes; native RTL layout & crisp 60fps UI (no WebView bottleneck); Kotlin plugin wraps `youtubedl-android` (`arm64-v8a` & `armeabi-v7a`), ML Kit Face Detection, Foreground Service & MediaStore; Windows uses native `Process.start` (`runInShell: false`) + Job Objects + Credential Manager; **Flutter 3.50 & Android SDK 34–36 are preinstalled** in this build VM. | Requires writing a thin Kotlin plugin for Android and a thin Win32 Job Object / ONNX helper for Windows desktop packaging. | **SELECTED** |
| Tauri v2 (Rust + Web UI) | Lightweight Windows binary; strong Rust memory safety. | Android still requires a full Kotlin plugin for `youtubedl-android`, ML Kit, and Foreground Service; WebView lifecycle struggles with heavy media previews and mirrors the monolithic WebView pitfalls of the reference APK. | Rejected |
| Separate Native Kotlin + Electron/React | First-party API access per OS. | Duplicates business logic, filtergraph builders, queue state machines, and tests across two stacks; high drift and breakage risk. | Rejected |

**Key Packages (verified ecosystem standards, pinned during Phase 2):**
- State management: `flutter_riverpod` (typed `Notifier` / `AsyncNotifier` controllers, zero build-context coupling, easy unit test overrides).
- Persistent queue DB: `drift` + `sqlite3_flutter_libs` (typed SQL migrations, WAL mode for crash-safe queue recovery).
- Secure credential storage: `flutter_secure_storage` (Android Keystore / EncryptedSharedPreferences & Windows Credential Manager).
- Drag & drop (Windows): `desktop_drop`; media preview: **`video_player`** (lightweight platform player — avoids ~30 MB `libmpv` bloat and `libavcodec` symbol clashes from `media_kit` on Android; graceful preview fallback on desktop where codecs aren't present); file picker: `file_picker`; path utilities: `path`, `path_provider`; share sheet: `share_plus`; HTTP client: `http` (HTTPS timeouts, zero telemetry); Windows process Job Objects: **`win32` + `ffi`** (pure Dart FFI — zero fragile custom C++ / ONNX glue in `windows/runner/`); i18n/RTL: `flutter_localizations`.

---

## 2. Repository Folder Structure

Every source file under `lib/`, `android/app/src/`, and `windows/runner/` is capped at **300 lines** and adheres to single responsibility.

```text
/home/antigravity/
├── SPEC.md
├── ARCHITECTURE.md
├── FEATURE_CHECKLIST.md
├── pubspec.yaml
├── analysis_options.yaml                 # strict lints: strict-casts, strict-raw-types, strict-inference
├── .github/workflows/build.yml           # Android split-ABI APK + Windows x64 release build CI
├── assets/
│   ├── fonts/                            # SIL-OFL embedded fonts (no runtime downloads!)
│   │   ├── Inter-Regular.ttf
│   │   ├── Inter-Bold.ttf
│   │   ├── NotoSansArabic-Regular.ttf
│   │   ├── NotoSansArabic-Bold.ttf
│   │   ├── NotoNastaliqUrdu-Regular.ttf
│   │   ├── NotoSansDevanagari-Regular.ttf
│   │   └── NotoSansDevanagari-Bold.ttf
│   ├── models/                           # fontconfig template
│   │   └── fonts.conf.template
│   └── icons/                            # Original Bagamber ClipStudio brand icons
├── lib/
│   ├── main.dart                         # App bootstrap & DI container wiring (<150 LOC)
│   ├── app.dart                          # Root MaterialApp, themes, router, shortcuts (<200 LOC)
│   ├── core/
│   │   ├── security/
│   │   │   ├── url_validator.dart        # http/https-only validation, normalization, platform detection
│   │   │   ├── path_sanitizer.dart       # traversal guard, Windows reserved names, bidi/emoji strip
│   │   │   ├── filtergraph_escaper.dart  # FFmpeg filter option, path & ASS payload escaping
│   │   │   ├── process_runner.dart       # Parameterized ProcessRunner interface (shell: false)
│   │   │   ├── process_runner_desktop.dart # Dart Process.start + timeout + win32 JobObject/taskkill
│   │   │   ├── windows_job_object.dart   # Pure Dart FFI Win32 Job Object (KILL_ON_JOB_CLOSE)
│   │   │   ├── process_runner_android.dart # MethodChannel bridge to Kotlin safe ProcessBuilder
│   │   │   ├── secret_store.dart         # OS Keystore / Credential Manager abstraction
│   │   │   └── redacted_logger.dart      # Structured logger redacting keys, cookies, user paths
│   │   ├── storage/
│   │   │   ├── storage_paths.dart        # Authorized Downloads & UUID temp workspace paths
│   │   │   ├── temp_workspace.dart       # Scoped temp dir with guaranteed finally() cleanup
│   │   │   ├── disk_space_guard.dart     # Free-space preflight check before download/render
│   │   │   ├── media_publisher.dart      # Android MediaStore publish / Windows atomic move
│   │   │   └── library_scanner.dart      # Local media & .srt/.meta.json sidecar index
│   │   ├── downloader/
│   │   │   ├── download_models.dart      # Sealed states, FormatSpec, DownloadJob, ProgressEvent
│   │   │   ├── download_state_machine.dart # Pure transition validator & invariants
│   │   │   ├── queue_repository.dart     # Persistent SQLite (Drift) queue store + crash recovery
│   │   │   ├── ytdlp_args_builder.dart   # Pure arg-array builder (MP4/MP3/metadata/cookies)
│   │   │   ├── ytdlp_progress_parser.dart # Stdout parser for %, speed, ETA, error classification
│   │   │   ├── metadata_fetcher.dart     # Video info & subtitle fetcher + stream URL cache
│   │   │   ├── download_scheduler.dart   # 1..4 parallel worker pool, pause/resume/retry/cancel
│   │   │   └── background_notifier.dart  # Android ForegroundService / Windows progress hook
│   │   ├── media_engine/
│   │   │   ├── media_models.dart         # ClipConfig, PlatformPreset, OverlaySpec, ProbeResult
│   │   │   ├── platform_presets.dart     # TikTok / Reels / Shorts specs & safe-zone rects
│   │   │   ├── ffprobe_parser.dart       # Duration, streams, rotation, audio presence, start_time
│   │   │   ├── crop_expression_builder.dart # Piecewise face-track segments & static crop rects
│   │   │   ├── split_screen_builder.dart # Main + looping BG stack & audio mix filter nodes
│   │   │   ├── overlay_builder.dart      # PNG overlay (hook/watermark/logo) filter nodes (NO drawtext!)
│   │   │   ├── overlay_png_renderer.dart # Flutter ui.Canvas/Paragraph -> transparent PNG (RTL/emoji safe)
│   │   │   ├── ass_subtitle_writer.dart  # SRT/ASS generator (captions + optional top boxed hook banner)
│   │   │   ├── filtergraph_builder.dart  # Composes ordered immutable stages -> -filter_complex
│   │   │   ├── ffmpeg_args_builder.dart  # Pre-roll seek + filtergraph + codec/faststart args
│   │   │   └── render_executor.dart      # Runs FFmpeg w/ progress parsing, cancel & cleanup
│   │   ├── ai_studio/
│   │   │   ├── ai_models.dart            # TranscriptCue, ViralHook, SocialMeta, FaceSample
│   │   │   ├── transcript_provider.dart  # YT VTT/JSON parser + audio extraction coordinator
│   │   │   ├── stt_provider.dart         # Dedicated STT adapter (Groq Whisper / OpenAI Whisper / Gemini audio)
│   │   │   ├── hook_finder.dart          # Provider-agnostic 60s+ full-context hook finder
│   │   │   ├── hook_offline_fallback.dart # Local transcript/energy heuristic (zero key needed)
│   │   │   ├── hook_cue_snapper.dart     # Snaps AI timestamps to sentence/cue boundaries
│   │   │   ├── caption_generator.dart    # Cue formatter (EN/UR/Roman UR/HI/AR/ES) + explicit no-STT notice
│   │   │   ├── social_meta_generator.dart # Viral title/caption/hashtag generator + fallback
│   │   │   ├── face_tracker.dart         # Unified FaceTracker interface + smoothing filter
│   │   │   ├── face_tracker_desktop.dart # Pure Dart/FFmpeg energy/saliency/center smart-crop fallback (zero C++ ONNX glue)
│   │   │   ├── provider_gemini.dart      # Optional BYOK Gemini REST adapter (HTTPS, timeout)
│   │   │   ├── provider_openai.dart      # Optional BYOK OpenAI/Groq/compatible REST adapter
│   │   │   └── llm_json_parser.dart      # Defensive JSON extractor & bounds validator
│   │   └── updater/
│   │       ├── update_models.dart        # ReleaseManifest, UpdateCheckResult, semver compare
│   │       └── update_checker.dart       # Configurable HTTPS manifest checker (off by default)
│   ├── state/
│   │   ├── action_result.dart            # Typed Idle/Loading/Success<T>/Failure state wrapper
│   │   ├── router_controller.dart        # Active tab, URL/file handoff between Download & AI Clip
│   │   ├── downloader_controller.dart    # Typed commands for DownloadScreen
│   │   ├── clip_controller.dart          # Typed commands for AiClipScreen & batch rendering
│   │   ├── library_controller.dart       # Typed commands for LibraryScreen
│   │   └── settings_controller.dart      # Typed commands for theme, keys, cookies, engine, updates
│   └── ui/
│       ├── theme/                        # 4 original themes (Midnight/Emerald/Gold/Daylight)
│       ├── shell/                        # Responsive BottomNav (<768px) & NavRail (>=768px)
│       ├── screens/
│       │   ├── download_screen.dart
│       │   ├── ai_clip_screen.dart
│       │   ├── library_screen.dart
│       │   └── settings_screen.dart
│       └── widgets/                      # Pure stateless/small widgets (JobCard, HookCard, SafeZonePreview, OverlayPanel, SplitScreenPanel, ToastBar)
├── android/
│   └── app/src/main/kotlin/com/bagamber/clipstudio/
│       ├── MainActivity.kt               # Intent receiver (ACTION_SEND), method channel host
│       ├── DownloadForegroundService.kt  # dataSync foreground service + STOP_ALL action
│       ├── EngineBootstrap.kt            # Initialize youtubedl-android, FFmpeg, qjs, fonts, CA
│       ├── EngineCapabilityProbe.kt      # Verifies libx264/libass/harfbuzz/fribidi/fontconfig at runtime
│       ├── SafeProcessRunner.kt          # ProcessBuilder arg-list exec + destroyForcibly tree kill
│       ├── FaceDetectorBridge.kt         # Offline ML Kit BlazeFace/FSSD frame sampler (OOM-safe)
│       └── MediaStorePublisher.kt        # Scoped Storage API 29+ gallery/Downloads publisher
├── windows/
│   └── runner/                           # Standard Flutter Windows runner (zero fragile C++/ONNX glue)
│       └── bin/                          # Optional release packaging slot: yt-dlp.exe, ffmpeg.exe, ffprobe.exe, qjs.exe + SHA256SUMS
└── test/
    ├── unit/security/                    # URL, path, escaping, redaction tests
    ├── unit/downloader/                  # State machine, 4-parallel scheduler, parser tests
    ├── unit/media_engine/                # Filtergraph matrix, RTL ASS, PNG overlays, split-screen, seek tests
    ├── unit/ai_studio/                   # STT adapter, cue snapping, offline fallback, JSON parser tests
    └── widget/                           # Screen mount & primary button wiring smoke tests
```

---

## 3. Module Dependency Boundaries

Strict unidirectional dependencies prevent circular coupling and accidental cross-feature breakage:

```mermaid
flowchart TD
    UI["ui/ (Pure Screens & Widgets)"] --> STATE["state/ (Typed Controllers & ActionResult)"]
    STATE --> DL["core/downloader/"]
    STATE --> ME["core/media_engine/"]
    STATE --> AI["core/ai_studio/"]
    STATE --> ST["core/storage/"]
    STATE --> UP["core/updater/"]
    DL --> SEC["core/security/"]
    DL --> ST
    ME --> SEC
    ME --> ST
    AI --> SEC
    AI --> ME
    UP --> SEC
    ST --> SEC
```

**Enforcement Rules:**
1. `ui/` **never** imports `core/security/process_runner*`, `dart:io` subprocess APIs, or SQLite directly.
2. `core/media_engine/` builders (`filtergraph_builder`, `overlay_builder`, `split_screen_builder`, `ass_subtitle_writer`) are **pure functions**: immutable config in → typed arg array / ASS string out, with zero filesystem/network side effects so every combination is unit-testable.
3. No file may exceed **300 lines**. If a file approaches 260 lines, split cohesive sub-components immediately.

---

## 4. State Machine Diagrams

### 4.1 Download Job State Machine (`core/downloader/download_state_machine.dart`)

```mermaid
stateDiagram-v2
    [*] --> QUEUED: enqueueUrls()
    QUEUED --> DOWNLOADING: workerSlotAvailable (max 1..4)
    QUEUED --> PAUSED: pauseItem / pauseAll
    QUEUED --> CANCELLED: cancelItem / cancelAll
    DOWNLOADING --> PAUSED: pauseItem / pauseAll (preserve .part)
    DOWNLOADING --> COMPLETED: exitCode == 0 & file verified
    DOWNLOADING --> FAILED: error (non-retryable or retries exhausted)
    DOWNLOADING --> QUEUED: retryable network/429 error (backoff)
    DOWNLOADING --> CANCELLED: cancelItem / cancelAll (kill process tree)
    PAUSED --> QUEUED: resumeItem / resumeAll
    PAUSED --> CANCELLED: cancelItem / cancelAll (delete .part)
    FAILED --> QUEUED: retryItem / retryAllFailed
    CANCELLED --> QUEUED: retryItem
    COMPLETED --> [*]
```

*App Crash / Restart Recovery:* On startup, any persisted DB row left in `DOWNLOADING` is safely normalized to `PAUSED` (if `.part` file exists) or `QUEUED`, preventing phantom stuck spinners.

### 4.2 Clip & Render Pipeline State Machine (`core/media_engine/` + `state/clip_controller.dart`)

```mermaid
stateDiagram-v2
    [*] --> IDLE
    IDLE --> PROBING: findViralHooks / renderClip
    PROBING --> FETCHING_TRANSCRIPT: Find Hooks flow
    FETCHING_TRANSCRIPT --> ANALYZING_HOOKS: YT VTT or STT audio cues ready
    ANALYZING_HOOKS --> IDLE: hooks displayed (snapped to cue boundaries)
    PROBING --> PREPARING_ASSETS: Render flow (disk space verified)
    PREPARING_ASSETS --> FACE_TRACKING: cropFocus == AutoFace
    PREPARING_ASSETS --> RENDERING: static / blur / split-screen crop
    FACE_TRACKING --> RENDERING: piecewise crop expr ready
    RENDERING --> PUBLISHING: exitCode == 0 & output verified
    PUBLISHING --> COMPLETED: MediaStore / Downloads atomic commit + .srt/.meta.json
    PROBING --> FAILED: invalid URL / corrupted input / low disk
    FETCHING_TRANSCRIPT --> FAILED: unrecoverable error
    ANALYZING_HOOKS --> FAILED: fatal parse error (else offline fallback)
    PREPARING_ASSETS --> FAILED: font/model/asset missing
    RENDERING --> FAILED: FFmpeg non-zero exit
    RENDERING --> CANCELLED: cancelActiveRender (kill tree + cleanup)
    FACE_TRACKING --> CANCELLED: cancelActiveRender
    PREPARING_ASSETS --> CANCELLED: cancelActiveRender
    COMPLETED --> IDLE: reset / new render
    FAILED --> IDLE: retry / dismiss
    CANCELLED --> IDLE: reset
```

---

## 5. Composable FFmpeg Filtergraph Pipeline

Every optional visual/audio feature compiles into an **isolated, typed filter stage** returning `{inputRefs, filterChains, outputLabel}`. Toggling any feature simply omits or appends its stage — it **never** mutates strings of neighboring stages.

```mermaid
flowchart LR
    S0["Stage 0: Input & Pre-Roll Seek (-ss calc via ffprobe start_time)"]
    S1["Stage 1: Frame Transform (AutoFace crop / BlurFit / Static / Split-Screen stack)"]
    S2["Stage 2: Hook Banner (ASS top-boxed style OR pre-rendered PNG overlay, first N sec)"]
    S3["Stage 3: Watermark (pre-rendered text PNG / image logo overlay scale+alpha)"]
    S4["Stage 4: Auto-Captions (subtitles=clip.ass w/ fontsdir, libass+HarfBuzz+FriBidi)"]
    S5["Stage 5: Audio Pipeline (optional skip if no audio; amix w/ BG loop; loudnorm)"]
    S6["Stage 6: Output Encode (libx264 CRF/maxrate, yuv420p, AAC 192k, +faststart)"]

    S0 --> S1 --> S2 --> S3 --> S4 --> S5 --> S6
```

**Determinism & Crash Prevention Guarantees:**
- **Zero `drawtext` for text overlays:** Hook Banners and Text Watermarks NEVER use FFmpeg `drawtext`. Hook Banners render either as a top-aligned boxed `libass` style inside `clip.ass` or as a pre-rendered transparent PNG (`overlay_png_renderer.dart` using Flutter's native HarfBuzz/Skia/Impeller text shaping + emoji fallback). Text Watermarks render as pre-rendered transparent PNGs composited via `overlay` + `colorchannelmixer=aa=<opacity>`.
- **Zero-audio safety:** `ffprobe_parser.dart` sets `hasAudio: bool`. When `false`, Stage 5 omits audio filter links and `-map` references instead of crashing FFmpeg.
- **ASCII temp workspace:** All files passed into `-filter_complex` (`subtitles=...`, watermark PNG, hook PNG, intermediate output) are staged inside an ASCII UUID directory (`<temp>/<uuid>/sub.ass`, `wm.png`), eliminating Windows drive-letter colon breakage, spaces, emojis, and RTL path overrides.
- **RTL & Indic shaping:** Urdu (`ur`) and Arabic (`ar`) captions are written as **ASS v4+ subtitles** with UTF-8 BOM + explicit `{\an2}`/`{\an5}`/`{\an8}` alignment and Unicode RTL isolate markers where mixed with English numerals/words, rendered via **`libass` + `HarfBuzz` + `FriBidi`** using bundled `Noto Nastaliq Urdu` / `Noto Sans Arabic`. Hindi (`hi`) uses `Noto Sans Devanagari` via `HarfBuzz` conjunct shaping.
- **STT fallback transparency:** If subtitles are absent and no BYOK STT provider (`Groq Whisper` / `OpenAI Whisper` / `Gemini Audio`) is configured, `caption_generator.dart` returns an explicit typed `CaptionsUnavailableReason.noSubtitlesOrSttProvider` so the UI informs the user clearly instead of burning empty captions.
- **Platform preset enforcement:** `TikTok`, `Instagram Reels`, and `YouTube Shorts` set exact canvas `1080×1920`, SAR `1:1`, `yuv420p`, max FPS `60`, and target bitrate caps cleanly in Stage 6.

---

## 6. Binary Bundling & ABI Strategy

| Platform / ABI | `yt-dlp` Runtime | `FFmpeg` + `ffprobe` | JS Solver (YT) | Face Detection | Estimated Added Size |
| --- | --- | --- | --- | --- | --- |
| **Android `arm64-v8a`** | `youtubedl-android` (`libpython.so` + `libpython.zip.so` + `yt-dlp` bundle) | Verified `youtubedl-android` `:ffmpeg` artifact (inspected in **Phase 2 Gate** for `libx264`, `libass`, `harfbuzz`, `fribidi`, `fontconfig` — replaced if any missing) | `libqjs.so` (QuickJS) | Bundled ML Kit Face Detection (offline `.tflite`) | ~55–68 MB APK (split ABI) |
| **Android `armeabi-v7a`** | Same `youtubedl-android` `armeabi-v7a` artifact | Same verified `armeabi-v7a` FFmpeg artifact | `libqjs.so` (`armeabi-v7a`) | Bundled ML Kit Face Detection (`armeabi-v7a`) | ~48–60 MB APK (split ABI) |
| **Windows `x64`** | Standalone `yt-dlp.exe` (PyInstaller official release) | Static GPL `ffmpeg.exe` + `ffprobe.exe` (with `libass`, `harfbuzz`, `fribidi`, `fontconfig`, `libx264`, `libmp3lame`, `libopus`, `libvpx`) | `qjs.exe` (or `deno.exe`) | Pure Dart/FFmpeg smart-crop & motion-energy tracker fallback (zero fragile C++ ONNX glue) | ~85–115 MB unpacked |

**Mandatory Phase 2 Native FFmpeg Verification Gate:**
Before building Phase 3 UI screens, inspect the actual Maven-downloaded `youtubedl-android` `:ffmpeg` AAR (`arm64-v8a` & `armeabi-v7a`) and verify `libffmpeg.zip.so` contains `libx264`, `libass`, `libharfbuzz`, `libfribidi`, and `libfontconfig` (plus runtime probe via `EngineCapabilityProbe.kt`). If any required library is missing, switch immediately to a verified full-featured Android FFmpeg artifact/build.

**Android Packaging Requirements:**
- `android:extractNativeLibs="true"` in `AndroidManifest.xml` (required for executing bundled `.so` binaries and unpacking `.zip.so` archives).
- ABI splits enabled in Gradle (`arm64-v8a` and `armeabi-v7a`) so users download only their device ABI (plus optional universal APK build).
- **Mandatory Binary Verification:** Build script checks `SHA-256` checksums of all bundled Windows binaries and verifies `ffmpeg -filters` includes `ass`, `overlay`, `boxblur`, `amix`, `loudnorm` and `ffmpeg -codecs` includes `libx264`, `aac`, `libmp3lame` before packaging.
- **No external runtime dependency:** Both Android APKs and Windows builds run 100% standalone with zero system Python or PC dependency required on Android.

---

## 7. Security & Reliability Architecture

1. **Zero Command Injection:**
   - Every invocation of `yt-dlp`, `ffmpeg`, and `ffprobe` goes through `ProcessRunner.run(executable, List<String> args, {timeout, onCancel})`.
   - `runInShell: false` on Dart/Windows; `ProcessBuilder(List<String>)` on Android Kotlin. No string interpolation into `/bin/sh` or `cmd.exe`.
   - Pass `--` before URLs / positional file args in `yt-dlp` so URLs starting with `-` can never be parsed as flags.
2. **URL & Endpoint Validation (`url_validator.dart`):**
   - Allow strictly `http` / `https` schemes for video sources; reject `file:`, `content:`, `data:`, `javascript:`, `ftp:`, embedded credentials (`user:pass@host`).
   - Enforce `https://` strictly for update manifest URLs and external AI provider URLs (explicit opt-in flag required only for `http://localhost` custom AI servers).
3. **Path Traversal & Filename Sanitization (`path_sanitizer.dart`):**
   - Strip null bytes, control chars, Unicode bidi overrides (`U+202A–U+202E`, `U+2066–U+2069`, `U+200E–U+200F`), path separators (`/`, `\`), `..` segments, illegal Windows chars (`<>:"|?*`), trailing dots/spaces, and Windows reserved basenames (`CON`, `PRN`, `AUX`, `NUL`, `COM1–9`, `LPT1–9`).
   - Cap filename length (<= 100 UTF-16 code units before extension) and verify `p.canonicalize(target)` starts with the authorized root directory.
4. **Filtergraph & Subtitle Escaping (`filtergraph_escaper.dart`):**
   - Separate escapers for (a) FFmpeg filter option values & file paths (Windows `\` → `/`, escaping `:`, `'`, `[`, `]`, `,`, `;`, `%`) and (b) ASS text payloads (escaping `{`, `}`, `\`, normalizing line breaks to `\N`). Hook banners & text watermarks use ASS or pre-rendered PNG overlays — never `drawtext`.
5. **Process Hygiene & Zero Orphans:**
   - **Android:** Track every running `Process` in a thread-safe map keyed by `jobId`; cancel/service-stop invokes `destroy()` → grace 500ms → `destroyForcibly()` (plus `youtubedl-android` cancel token).
   - **Windows:** Pure Dart FFI (`win32` package) attaches every child `yt-dlp`/`ffmpeg` process to a Win32 Job Object configured with `JOB_OBJECT_LIMIT_KILL_ON_JOB_CLOSE`, with `taskkill /T /F /PID` fallback — zero custom C++ runner code, zero orphan processes.
   - Enforce idle/read timeouts and wall-clock timeouts.
6. **Secret Protection & Redacted Logging:**
   - AI API keys & cookie contents live exclusively in Android Keystore / Windows Credential Manager (never in plain JSON prefs, logs, or source code).
   - `redacted_logger.dart` scrubs patterns resembling API keys (`AIza...`, `sk-...`, `gsk_...`), `Cookie:` / `Authorization:` headers, and user home directory paths before writing rotating logs.
7. **Android Network Security:**
   - No global `android:usesCleartextTraffic="true"`. Ship a restrictive `network_security_config.xml` enforcing HTTPS by default.
8. **Auto-Updater Safety (`core/updater/`):**
   - Default `manifestUrl` is empty (`""`) — updater is cleanly inactive until configured by the user or release maintainer.
   - Validates HTTPS, semver strict increase, and optional SHA-256 digest before prompting the user to open/install. Never silently executes downloaded binaries.

---

## 8. Verification & Build Strategy (Phase 2.5 & Phase 5 Gates)

| Check Layer | Tooling | Pass Gate |
| --- | --- | --- |
| Android Native FFmpeg Inspection (Phase 2 Gate) | Inspect Maven `:ffmpeg` AAR (`arm64-v8a` & `armeabi-v7a`) for `libx264`, `libass`, `libharfbuzz`, `libfribidi`, `libfontconfig` | All 5 verified present (or replaced before Phase 3) |
| Phase 2.5 Early Build Gate | `flutter analyze` + `flutter build apk --release --split-per-abi` (`arm64-v8a`, `armeabi-v7a`) | Clean compile of Gradle, `youtubedl-android`, FFmpeg, ML Kit & SDK versions BEFORE Phase 3 |
| Static Analysis & Strict Types | `flutter analyze` (strict casts/inference/raw-types) | 0 errors, 0 warnings |
| Unit Tests | `flutter test test/unit/` (sanitizer, URL guard, escaping, redaction, state machine, 4-parallel concurrency scheduler, FFmpeg filtergraph matrix incl. RTL ASS + PNG overlays + split-screen + zero-audio, STT adapter, cue snapper, offline AI fallback) | 100% pass |
| UI & Wiring Smoke Tests | `flutter test test/widget/` (mounts all 4 screens, triggers every primary button against mock controllers, asserts loading/success/error state transitions & no uncaught exceptions) | 100% pass |
| Windows `x64` Compilation | Reproducible `.github/workflows/build.yml` (`windows-latest` runner: `flutter analyze`, `flutter test`, `flutter build windows --release`) | Zero custom C++/ONNX runner glue; pure Dart `win32` FFI compiles cleanly on first try |
| File Size Audit | Automated script checking line counts in `lib/`, `android/.../kotlin/`, `windows/runner/` | Zero monolithic files > 300 lines |
| Clean-Room Audit | Regex scan across repo confirming zero original brand strings, phone/WhatsApp links, or hardcoded third-party URLs/keys | 0 matches |

---

## 9. Phase 2–5 Implementation Roadmap
- **Phase 2:** Scaffold Flutter project (`Bagamber ClipStudio`), configure strict `analysis_options.yaml`, verify Android `:ffmpeg` AAR native codecs/filters (`libx264`, `libass`, `harfbuzz`, `fribidi`, `fontconfig`), create modular `core/`, `state/`, `ui/` skeleton, Android Kotlin plugins, pure Dart `win32` Job Object helper, bundled SIL-OFL fonts, `.github/workflows/build.yml`, and `FEATURE_CHECKLIST.md`.
- **Phase 2.5 (Early Build Gate):** Run `flutter analyze`, Phase 2 unit tests, and `flutter build apk --release --split-per-abi` (`arm64-v8a` & `armeabi-v7a`) to validate Gradle, `youtubedl-android`, FFmpeg, ML Kit, and Android SDK compilation before Phase 3.
- **Phase 3:** Implement full feature parity across Download (4-parallel + queue DB + Foreground Service), AI Clip (Direct URL + local + Hook Finder + STT + Face-Tracking + Split-Screen + Presets + ASS/PNG Overlays + Viral Caption copy), Library, and Settings (4 themes, BYOK keys, cookies, diagnostics, configurable updater).
- **Phase 4:** Security & resilience hardening pass (escaping fuzz tests, low-disk/zero-audio/429/cancel tests, redacted logger, Windows path edge cases).
- **Phase 5:** Run full automated regression shield, static analysis, Android split-ABI APK build, CI workflow for Windows `x64`, and deliver verification report + completed `FEATURE_CHECKLIST.md`.
