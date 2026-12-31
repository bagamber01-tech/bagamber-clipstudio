# Bagamber ClipStudio — Feature & Regression Checklist

Status legend: `[ ]` Pending · `[~]` Implemented (needs live device / Windows host test) · `[x]` Implemented & Verified

## 1. Architecture & Clean-Room Gates
- [x] `SPEC.md` & `ARCHITECTURE.md` created with all 5 refinements
- [x] Reference APK & extracted scratch files permanently deleted
- [x] Clean-room grep audit across `lib/`, `android/app/src/`, `windows/runner/` (0 matches)
- [x] Android `youtubedl-android:ffmpeg:0.18.1` verified (`libx264`, `libass`, `harfbuzz`, `fribidi`, `fontconfig` in both `arm64-v8a` & `armeabi-v7a`)
- [x] Bundled SIL-OFL static fonts (`NotoSans`, `NotoSansArabic`, `NotoNastaliqUrdu`, `NotoSansDevanagari`)
- [x] Strict modular architecture (`<= 300` lines/file — largest is `download_scheduler.dart` at 295 lines; 0 analyzer errors/warnings)
- [x] Zero `drawtext` for Hook Banner & Text Watermarks (ASS boxed style / pre-rendered PNG overlay)
- [x] Lightweight `video_player` on Android (no `media_kit` bloat)
- [x] Pure Dart `win32` FFI Job Objects on Windows (no custom C++/ONNX runner glue)
- [x] Phase 2.5 Early Build Gate passed (`arm64-v8a` & `armeabi-v7a`)
- [x] Phase 5 Final Verification Gate passed (28/28 tests, `app-arm64-v8a-release.apk` 79.6 MB & `app-armeabi-v7a-release.apk` 72.0 MB)

## 2. Core Security & Storage
- [x] URL validator (`http`/`https` only; strict `https` for AI/updater; unit tested)
- [x] Filename & path sanitizer (traversal, Windows reserved names, bidi overrides, emoji strip; unit tested)
- [x] Filtergraph & ASS payload escaper (fuzz tested with quotes, colons, brackets, %, emojis)
- [x] Parameterized `ProcessRunner` (`runInShell: false` / Kotlin `ProcessBuilder` / `--` delimiter)
- [x] Redacted structured logger (API keys, auth headers, cookies, user home paths; unit tested)
- [x] OS secure credential store adapter (Android Keystore / Windows Credential Manager via `flutter_secure_storage`)
- [x] Scoped ASCII UUID temp workspace with guaranteed cleanup
- [x] Disk-space preflight guard (`DiskSpaceGuard`)
- [~] MediaStore Scoped Storage publisher (`MediaStorePublisher.kt` compiled; verify on physical Android 10–15 device)

## 3. Download Screen (4-Parallel Bulk Downloader)
- [x] Multi-line URL paste / drag-and-drop (`desktop_drop`) / `.txt` batch import
- [x] Format selector (`Best MP4`, `1080p MP4`, `720p MP4`, `480p MP4`, `MP3 192k`, `MP3 320k`)
- [x] Metadata & format inspection (timeout + JSON parser unit tested)
- [x] Persistent SQLite queue DB + crash recovery (`DOWNLOADING -> PAUSED/QUEUED`; verified via FFI SQLite test)
- [x] 1–4 parallel worker pool with state machine (`QUEUED/DOWNLOADING/PAUSED/COMPLETED/FAILED/CANCELLED`; peak concurrency test passed)
- [x] Per-item & bulk Pause, Resume, Retry, Cancel, Clear Done
- [~] Android Foreground Service (`DownloadForegroundService.kt` `dataSync` + `STOP_ALL` compiled; verify live notification on physical device)
- [~] `ACTION_SEND` Share Sheet link intake (manifest + `MainActivity.kt` + `app.dart` wired; verify on physical device)
- [x] Send link / completed video directly to AI Clip

## 4. AI Clip & Creator Studio
- [x] Direct Link → 9:16 clip & Local Video import (file picker + drag-drop + handoff)
- [x] Clip Length (`30s`, `45s`, `60s`, `90s`, `60s+ Full Context`) & Count (`3/5/7/10/12`)
- [x] Dedicated `stt_provider.dart` + `stt_providers_impl.dart` (Groq Whisper / OpenAI Whisper / Gemini Audio)
- [x] Explicit UI notice when Offline Heuristic has no subtitles & no STT provider (unit tested)
- [x] 60s+ Full-Context Viral Hook Finder + cue boundary snapping + offline fallback (unit tested)
- [x] Batch export selected hooks
- [x] 1-Click Platform Presets (`TikTok`, `Instagram Reels`, `YouTube Shorts`) + Safe-Zone Guide toggle (smoke tested)
- [x] Aspect Ratio (`9:16`, `1:1`, `16:9`) & Crop Focus (`Auto Face`, `Split-Screen`, `Blur Fit`, `Center`, `Left`, `Right`)
- [x] Split-Screen Gaming / Custom Background Loop + ratio + audio mix sliders (unit + smoke tested)
- [x] Hook Banner (ASS top-boxed / PNG overlay, RTL/Indic/emoji safe; unit tested)
- [x] Text & Image Watermark (position, opacity, scale; PNG overlay, RTL/Indic/emoji safe)
- [x] Auto-Captions (`EN`, `UR`, `Roman UR`, `HI`, `AR`, `ES`) + `.SRT` sidecar + RTL shaping (ASS unit tested)
- [x] 1-Tap Copy Viral Caption & Hashtags (with instant feedback)
- [x] Pre-roll PTS seek & zero-audio video safety (unit tested)
- [x] Cancel active render cleanly (kills child process tree + cleans temp workspace)

## 5. Library & Settings
- [x] Library filters (`All`, `Downloads`, `Clips`, `Audio`), search, sort, disk usage badge (smoke tested)
- [x] Inline preview (`video_player`), Open in System Player, Single/Batch Share, Delete w/ sidecars, Copy sidecar meta
- [x] 4 themes (`Midnight`, `Emerald`, `Royal Gold`, `Daylight`)
- [x] BYOK AI Provider config (key in OS keystore, Save/Clear Key, Custom HTTPS endpoint + opt-in localhost toggle)
- [~] Optional YouTube session cookies (`cookies.txt` import/clear implemented; optional in-app WebView sign-in deferred to v1.1 if desired)
- [x] Engine capability probe (`yt-dlp`, `FFmpeg` `libx264`/`libass`/`harfbuzz`/`fribidi`/`fontconfig`, `QuickJS`, fonts)
- [x] Configurable Auto-Updater (HTTPS manifest URL, blank/disabled by default; unit + smoke tested)
- [x] Diagnostics (Clear temp cache, Copy redacted debug log) & Windows keyboard shortcuts (`Ctrl+1..4`, `F5`)
- [~] Windows `x64` `.exe` build (`.github/workflows/build.yml` `windows-latest` job ready; cannot cross-compile on Linux VM)
