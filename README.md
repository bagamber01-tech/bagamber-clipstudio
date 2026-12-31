# Bagamber ClipStudio

Clean-room, local-first **Bulk Video Downloader & AI Short-Form Clipping Suite** for **Android (`arm64-v8a`, `armeabi-v7a`)** and **Windows Desktop (`x64`)**.

## Key Features
- **Multi-Platform Bulk Downloader:** YouTube & Shorts (up to 1080p MP4, MP3 192k/320k), TikTok, Instagram Reels/Posts, Facebook, X, Pinterest, and Threads via `yt-dlp` + QuickJS (`libqjs`). Up to **4 parallel downloads** with persistent SQLite queue, crash recovery, Pause/Resume/Retry/Cancel, and Android Foreground Service (`dataSync`).
- **AI Clip & Creator Studio:** Direct link → 9:16 vertical clip + local video import, **60s+ Full-Context Viral Hook Finder** (BYOK Gemini / OpenAI / Groq / Custom HTTPS + offline heuristic fallback), dedicated **STT adapter** (`Groq Whisper` / `OpenAI Whisper` / `Gemini Audio`), smooth **Auto-Face Crop**, **Split-Screen Gaming/BG Loops**, **1-Click TikTok / Reels / Shorts Presets** with Safe-Zone Guide, and **1-Tap Copy Viral Caption & Hashtags**.
- **RTL, Indic & Emoji-Safe Overlays:** Hook Banners & Text Watermarks never use FFmpeg `drawtext` — rendered via ASS top-boxed styles or pre-rendered transparent PNGs with bundled SIL-OFL static fonts (`Noto Sans`, `Noto Sans Arabic`, `Noto Nastaliq Urdu`, `Noto Sans Devanagari`) shaped via `libass` + `HarfBuzz` + `FriBidi`.
- **Local-First Library & Security:** Parameterized process execution (`shell: false` / `ProcessBuilder`), strict URL/path sanitization, redacted debug logs, OS-secured API key storage (Android Keystore / Windows Credential Manager), and zero hardcoded keys or third-party endpoints.

## Documentation
- [SPEC.md](SPEC.md) — Screen-by-screen & button-by-button functional specification
- [ARCHITECTURE.md](ARCHITECTURE.md) — Modular architecture (`<= 300` lines/file), state machines, filtergraph pipeline & security model
- [FEATURE_CHECKLIST.md](FEATURE_CHECKLIST.md) — Regression & verification tracker

## Automated Builds (GitHub Actions)
Every push to `main` runs `.github/workflows/build.yml`:
- **`analyze_and_test`:** `flutter analyze`, `flutter test`, and 300-line modularity audit.
- **`build_android`:** Builds signed split-ABI APKs (`app-arm64-v8a-release.apk`, `app-armeabi-v7a-release.apk`) + `SHA256SUMS.txt` → artifact `bagamber-clipstudio-android-apks`.
- **`build_windows`:** Downloads & verifies official `yt-dlp.exe`, BtbN Win64 GPL `ffmpeg.exe`/`ffprobe.exe` (`libx264`, `libass`, `libharfbuzz`, `libfribidi`), and `qjs.exe`, builds `flutter build windows --release`, bundles binaries into `Release/bin/`, and uploads **`bagamber-clipstudio-windows-x64-portable`**.

## Local Verification
```bash
flutter pub get
flutter analyze --no-fatal-infos
flutter test
flutter build apk --release --split-per-abi --target-platform=android-arm64,android-arm
```

*Note: Android APKs built by default CI use the Android debug signing key for sideload testing. Configure a persistent release keystore via GitHub Secrets before public distribution.*
