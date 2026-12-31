# Bagamber ClipStudio — Product & Functional Specification (`SPEC.md`)

**Brand Name:** Bagamber ClipStudio  
**Android Package ID:** `com.bagamber.clipstudio`  
**Windows Executable:** `BagamberClipStudio.exe`  
**Version:** `1.0.0` (Clean-Room Specification)  
**Target Platforms:** Android (`arm64-v8a`, `armeabi-v7a`, API 24–34+) & Windows Desktop (`x64`, Windows 10/11)

> **Clean-Room Compliance Statement**  
> This specification was produced solely by observing high-level functional capabilities, Android manifest requirements, UI flows, and bundled media-engine patterns of a reference Android APK, which was deleted immediately after inspection. Zero original branding, package identifiers, source code, UI assets, support/contact bars, phone/messaging links, trial/lockout/license gates, hardcoded API keys, or third-party update/cloud URLs are carried into Bagamber ClipStudio. All optional external endpoints (AI providers, release-check manifest) are user-configurable or blank/disabled by default.

---

## 1. Phase 1 Reference Inspection Findings

### 1.1 Functional & Technical Capabilities Observed
| Area | Reference APK Finding | Bagamber ClipStudio Target |
| --- | --- | --- |
| Target SDK / Permissions | `minSdk=24`, `targetSdk=34`, `INTERNET`, `ACCESS_NETWORK_STATE`, `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_DATA_SYNC`, `POST_NOTIFICATIONS`, `READ_MEDIA_VIDEO`, `READ_MEDIA_AUDIO`, legacy storage (`maxSdkVersion=29/32`), `<queries>` for `ACTION_PICK` & `ACTION_GET_CONTENT` (`video/*`) | Same runtime permissions plus stricter network security (no blanket cleartext traffic) and Android 10+ Scoped Storage / MediaStore publishing (no `requestLegacyExternalStorage` reliance). |
| Share Sheet Intake | `ACTION_SEND` (`text/plain`) intent filter on main activity | Supported on Android: shared video links route directly to **Download** or **AI Clip** (user-selectable quick prompt or last active mode). |
| Embedded Media Stack | `arm64-v8a` only: `libpython.so` + `libpython.zip.so`, `libffmpeg.so` + `libffmpeg.zip.so` (`libavcodec`/`libx264`/`libx265`/`libvpx`/`libdav1d`/`librav1e`/`libmp3lame`/`libopus`/`libass`/`libharfbuzz`/`libfribidi`/`libfreetype`/`libfontconfig`/`libzimg`/`librubberband`/`libsoxr`/`libvidstab`), `libffprobe.so`, `libqjs.so` (QuickJS runtime for YouTube JS solver) | **Both `arm64-v8a` and `armeabi-v7a`** on Android, plus bundled Windows `x64` binaries (`yt-dlp.exe`, `ffmpeg.exe` w/ `libass`+`HarfBuzz`+`FriBidi`, `ffprobe.exe`, `qjs.exe`). |
| Face Detection | Bundled offline ML Kit Face Detection (`libface_detector_v2_jni.so` + BlazeFace/FSSD `.tflite` models) | Offline ML Kit Face Detection on Android (sampled, OOM-safe); ONNX/YuNet lightweight offline detector on Windows `x64`. |
| TLS & Font Config | CA bundle bootstrap for embedded Python HTTPS + fontconfig bootstrap for `libass`/Arabic shaping | Bundled CA certificate trust check + embedded SIL-OFL fonts (`Noto Sans`, `Noto Sans Arabic`, `Noto Nastaliq Urdu`, `Noto Sans Devanagari`) with deterministic `fontconfig` path resolution. |
| Media Pipeline Edge Cases | Non-zero pre-roll PTS offset detection for accurate seeking, resolved stream URL caching for multi-clip batch jobs, subtitle VTT/JSON extraction before audio transcription fallback, AI hook start snapping to transcript cue boundary, batch export counter, MediaStore scan & multi-file share | Retained as clean-room modular features inside `core/media_engine/`, `core/downloader/`, and `core/ai_studio/`. |
| Reference UI Structure | Single-file WebView HTML/JS with monolithic native bridge; 3 tabs (`AI Clip`, `Library`, `Settings`), 4 visual themes (`Midnight`, `Emerald`, `Royal Gold`, `Daylight`) | Native cross-platform UI (zero monolithic bridge), **4 tabs** restoring full **Bulk Downloader** parity alongside `AI Clip`, `Library`, and `Settings`, keeping the 4-theme selector with original Bagamber ClipStudio styling. |
| Background Service | Foreground Service (`dataSync`) with progress notification and `STOP_ALL` action | Retained on Android with per-job/aggregate progress notification and safe cancellation; Windows tray/window progress indicator + taskbar badge. |
| Optional Session Cookies | In-app WebView sign-in + `cookies.txt` import/clear for public videos gated by sign-in/age checks | Retained strictly as an optional, user-controlled, OS-secured feature (never tied to licensing or telemetry). |

### 1.2 Reference Gaps Closed in Bagamber ClipStudio
The reference APK lacked or dropped several capabilities required for mobile & desktop parity. Bagamber ClipStudio adds:
1. Full **Multi-Platform Bulk Video & Audio Downloader** tab (up to 4 parallel downloads, Pause/Resume/Retry/Cancel, MP3 extraction, format/quality picker).
2. **`armeabi-v7a`** Android ABI support alongside `arm64-v8a`.
3. **Split-Screen Gaming & Custom Background Loops** (aspect-aligned vertical stack + audio mix slider).
4. **Image Watermark** overlay (PNG/JPG/WebP logo with position, opacity, and scale) alongside `@Handle` text watermark.
5. **1-Click Platform Presets** (`TikTok`, `Instagram Reels`, `YouTube Shorts`) with exact encoding specs + visual **Safe-Zone Guide** preview toggle.
6. **1-Tap Copy Viral Caption & Hashtags** button with instant toast/checkmark feedback.
7. **Windows Desktop UX**: responsive navigation rail, drag-and-drop URL/file zones, keyboard shortcuts, and Downloads folder launch.
8. **Modular anti-breakage architecture** with provider-agnostic AI (offline fallback included) and automated test suite.

### 1.3 Strictly Excluded Items (Clean-Room Rule)
- Original app name, package ID, launcher icons, and promotional copy.
- Hardcoded messaging/phone numbers, chat buttons, and support/promo bars.
- Trial timers, lockout modals, HMAC device-lock checks, license activation inputs/endpoints, and clock-rollback detection.
- Hardcoded API keys or cloud backend base URLs.
- Third-party GitHub release URLs and update manifest endpoints.

---

## 2. Global App Shell & Navigation

### 2.1 Responsive Layout
- **Android / Narrow Window (`< 768px` width):** Top compact app bar (brand mark, active jobs pill, quick theme toggle or status dot) + persistent **4-tab bottom navigation bar** (`Download`, `AI Clip`, `Library`, `Settings`).
- **Windows Desktop / Tablet (`>= 768px` width):** Persistent **left navigation rail** (collapsible labels, 4 routes, active job queue badge, engine status pill, Downloads folder shortcut) + multi-column workspace canvas (e.g., controls on left, live 9:16 preview / queue / hook list on right).

### 2.2 Themes (Original Bagamber ClipStudio Palette)
| Theme ID | Display Name | Style |
| --- | --- | --- |
| `midnight` | Midnight (Default) | Deep charcoal-indigo dark canvas, electric violet-blue accent |
| `emerald` | Emerald | Dark slate-teal canvas, crisp mint-emerald accent |
| `gold` | Royal Gold | Warm obsidian dark canvas, amber-gold accent |
| `daylight` | Daylight | Clean neutral light canvas, high-contrast cobalt accent |

### 2.3 Global Indicators & Overlays
- **Active Job Pill (App Bar / Rail):** Shows live count of active downloads/renders; tapping navigates to the active queue or opens an in-place progress drawer.
- **Engine Bootstrap Banner (non-blocking):** Shown only while initializing bundled binaries on first launch, or with an actionable Retry button if extraction fails.
- **Optional Update Banner (non-intrusive):** Shown only if the user has configured an HTTPS release manifest URL and a strictly newer semver is detected. Never blocks app usage.
- **Toast / Snackbar Feedback:** Clear status confirmations (`Copied caption & hashtags`, `Saved to Downloads`, `Permission needed — Open Settings`).

---

## 3. Supported Platforms (Downloader & Direct Link-to-Clip)
Via bundled `yt-dlp` (with QuickJS JS runtime for extraction compatibility):
- **YouTube** (standard videos, **Shorts**, playlists/individual items) — up to `1080p Full HD MP4`, `720p`, `480p`, `360p`, `MP3` audio extraction (`128/192/320 kbps`), and Direct Link-to-Clip.
- **TikTok** (videos, no-watermark stream where publicly exposed).
- **Instagram** (Reels, Videos, public Posts).
- **Facebook** (public Videos, Reels, Watch).
- **X (Twitter)** (videos/GIFs).
- **Pinterest** (video Pins).
- **Threads** (public video posts).

> Note: DRM-protected, private non-authorized, or login-walled content without user-supplied authorized cookies is cleanly reported with an actionable error message and never bypassed.

---

## 4. Screen-by-Screen & Button-by-Button Specification

Every button below maps 1:1 to a **typed controller method** in `state/`. Each method exposes explicit `idle | loading | success | error` states so buttons show progress spinners, prevent double-submission, and never silently fail.

### 4.1 Screen 1: Download (`DownloadScreen`)
Multi-platform bulk downloader with configurable concurrency (`1–4`, default `4` on capable devices, auto-clamped to `2` on low-RAM `armeabi-v7a` devices).

**Top Input Card:**
- **URL Input Box** (single line or expandable multi-line batch box; supports drag-and-drop URLs/text files on Windows).
- **Format Quick Selector:** `1080p MP4` | `720p MP4` | `480p MP4` | `Best MP4` | `MP3 192k` | `MP3 320k`.
- **Save Location Chip:** Displays authorized Downloads subfolder (`Downloads/BagamberClipStudio/`).

| Control / Button | Typed Controller Action | Loading / Success / Error Behavior |
| --- | --- | --- |
| `Paste` | `downloaderCtrl.pasteFromClipboard()` | Reads clipboard, validates `http`/`https`, deduplicates, populates input; toast if empty/invalid URL. |
| `Inspect` (Fetch Info) | `downloaderCtrl.fetchMetadata(urls)` | Fetches title, thumbnail, duration, platform badge, and available formats (timeout 20s); displays inline error per bad URL. |
| `Add to Queue` | `downloaderCtrl.enqueueUrls(urls, formatSpec)` | Validates URLs, persists items to queue DB as `QUEUED`, starts workers up to concurrency cap; clears input on success. |
| `Download Now` | `downloaderCtrl.enqueueAndStart(urls, formatSpec)` | Same as `Add to Queue` and ensures queue runner is active (triggers Android Foreground Service). |
| `Send to AI Clip` | `routerCtrl.openAiClipWithUrl(url)` | Validates URL and switches to **AI Clip** with URL pre-filled and auto-probe ready. |
| `Import .txt Batch` | `downloaderCtrl.importUrlListFile()` | Opens file picker (`.txt`), parses one URL per line, ignores blank/invalid lines, shows added/skipped summary. |

**Bulk Queue Toolbar:**
- **Concurrency Selector (`1–4`):** `downloaderCtrl.setMaxConcurrency(n)`.
- **Filter Chips:** `All`, `Active`, `Queued`, `Paused`, `Completed`, `Failed`.

| Control / Button | Typed Controller Action | Behavior |
| --- | --- | --- |
| `Pause All` | `downloaderCtrl.pauseAll()` | Signals active workers to stop cleanly (preserving `.part` files) and marks `QUEUED`/`DOWNLOADING` → `PAUSED`. |
| `Resume All` | `downloaderCtrl.resumeAll()` | Moves `PAUSED` → `QUEUED` and resumes workers. |
| `Retry Failed` | `downloaderCtrl.retryAllFailed()` | Resets `FAILED` items (respecting retry backoff) → `QUEUED`. |
| `Cancel All` | `downloaderCtrl.cancelAll()` | Force-terminates child `yt-dlp` process trees, deletes partial temp files, sets status → `CANCELLED`. |
| `Clear Completed` | `downloaderCtrl.clearCompleted()` | Removes finished/cancelled rows from queue DB (**never** deletes saved media files). |

**Per-Item Queue Card** (thumbnail, sanitized title, platform badge, format, progress bar, speed, ETA, file size, state badge):
- `Pause` → `downloaderCtrl.pauseItem(jobId)` (when `DOWNLOADING`/`QUEUED`)
- `Resume` → `downloaderCtrl.resumeItem(jobId)` (when `PAUSED`)
- `Retry` → `downloaderCtrl.retryItem(jobId)` (when `FAILED`/`CANCELLED`)
- `Cancel` → `downloaderCtrl.cancelItem(jobId)` (when active/queued/paused; terminates child process tree)
- `Open` → `libraryCtrl.openFile(outputPath)` (when `COMPLETED`)
- `Clip` → `routerCtrl.openAiClipWithLocalFile(outputPath)` (when `COMPLETED` video)
- `Remove` → `downloaderCtrl.removeItem(jobId)` (removes queue row only)
- `Format Menu` (pre-start) → `downloaderCtrl.changeItemFormat(jobId, formatSpec)`

---

### 4.2 Screen 2: AI Clip & Creator Studio (`AiClipScreen`)
Supports both **Direct URL → 9:16 Viral Clip** and **Local Video Import**, plus AI Viral Hook Finder, Overlay Studio, and Split-Screen composition.

**A. Source & AI Viral Hook Finder Card:**
- **Source Mode Segmented Toggle:** `From Link` | `Local Video`.
- **Video URL Field** (when `From Link`) + **Drag-and-Drop Zone** (Windows, accepts `.mp4`, `.mov`, `.mkv`, `.webm`, `.m4v` or pasted video URL).
- **Clip Length Dropdown:** `30s Short` | `45s Reel` | `60s Short` (default) | `90s Story` | `60s+ Full Context`.
- **Hook Count Dropdown:** `Top 3` | `Top 5` (default) | `Top 7` | `Top 10` | `Top 12 (Max)`.
- **AI Provider Pill:** Shows active provider (`Gemini` / `OpenAI` / `Groq` / `Offline Heuristic`).

| Control / Button | Typed Controller Action | Behavior |
| --- | --- | --- |
| `Paste Link` | `clipCtrl.pasteSourceUrl()` | Validates URL, populates source field. |
| `Pick from Gallery` *(Android)* | `clipCtrl.pickLocalVideoGallery()` | Uses system Photo/Video Picker (`ACTION_PICK`), handles revoked perms gracefully. |
| `Browse Files` | `clipCtrl.pickLocalVideoFiles()` | Opens file picker for local video(s); probes duration/resolution/audio stream via `ffprobe`. |
| `Find Viral Hooks` | `clipCtrl.findViralHooks()` | Pipeline: fetch/cache transcript (YT subtitles → Whisper/AI audio → offline silence/energy heuristic), analyze for 60s+ full-context hooks, snap start/end to cue boundaries, render ranked hook cards. |
| `Select All Hooks` / `Clear Selection` | `clipCtrl.toggleAllHooks(bool)` | Batch toggles checkboxes on returned hook cards. |
| `Export Selected Hooks (Batch)` | `clipCtrl.startBatchClipRender()` | Queues all selected hooks sequentially (reusing cached stream URL when from link) with batch progress `x / N`. |

**Hook Result Card** (checkbox, timestamp range `MM:SS – MM:SS`, duration badge, virality score `0–100`, reasoning summary, editable hook title, viral caption & hashtags preview):
- `Preview / Load into Editor` → `clipCtrl.applyHookToEditor(hookId)` (fills Start, End, Title, Hook Banner text, Caption/Hashtags).
- `Copy Caption & Hashtags` → `clipCtrl.copyHookSocialMeta(hookId)` (copies title + description + niche hashtags; instant checkmark + toast).
- `Render This Clip` → `clipCtrl.renderSingleHook(hookId)`.

**B. 1-Click Platform Presets & Framing Card:**
| Preset | Resolution | FPS | Video Bitrate | Audio | Safe-Zone Guide |
| --- | --- | --- | --- | --- | --- |
| `TikTok` | `1080×1920` (9:16) | `30 / 60` (source-matched cap 60) | `8 Mbps` (CRF 20 cap) | `AAC 192k 48kHz` | Right icon rail + bottom caption bar mask |
| `Instagram Reels` | `1080×1920` (9:16) | `30 / 60` | `8 Mbps` (CRF 20 cap) | `AAC 192k 48kHz` | Top header + bottom bio/audio + right icons |
| `YouTube Shorts` | `1080×1920` (9:16) | `30 / 60` | `10 Mbps` (CRF 19 cap) | `AAC 192k 48kHz` | Bottom channel/title + right action stack |

- **Aspect Ratio Chips:** `9:16 Shorts` | `1:1 Square` | `16:9 Original`.
- **Crop Focus Chips:** `Auto Face` | `Split-Screen` | `Blur Fit` | `Center` | `Left` | `Right`.
- **Split-Screen Panel** *(visible when `Split-Screen` selected)*:
  - `Pick Background / Gameplay Loop` → `clipCtrl.pickSplitBackgroundVideo()` (local looping video; validates codec & duration).
  - **Layout Ratio Slider:** Top Main / Bottom BG (`50/50`, `55/45`, `60/40`, `65/35`).
  - **Position Toggle:** `Main Top / BG Bottom` | `Main Bottom / BG Top`.
  - **Audio Mix Sliders:** Main Audio (`0–100%`, default `100%`), BG Audio (`0–100%`, default `10%` or muted).
- **Safe-Zone Guide Toggle:** `clipCtrl.toggleSafeZonePreview(bool)` (preview-only overlay, never burned into output video!).

**C. Overlay Studio Card:**
- **Hook Banner Toggle** (`Enable top hook banner`) + **Text Input** (auto-filled from hook) + **Duration** (`2.5s / 3.8s / 5s / Full`) + **Color Theme** (`Bold Yellow / Dark Pill / Red Alert / Clean White`). Rendered safely via **ASS boxed top-aligned style (`libass`/`HarfBuzz`/`FriBidi`) or pre-rendered transparent PNG overlay** — never FFmpeg `drawtext` — so Urdu, Arabic, Hindi, and emojis render intact.
- **Auto-Captions Toggle** (`Burned on video + export .SRT sidecar`):
  - **Language Selector:** `English (en)`, `Urdu (ur — RTL)`, `Roman Urdu (roman_ur)`, `Hindi (hi — Devanagari)`, `Arabic (ar — RTL)`, `Spanish (es)`.
  - **Style Chips:** `Bold Yellow`, `Clean White`, `Neon Cyan`.
  - **Position Chips:** `Bottom (Safe)` | `Center`.
  - **RTL Preview Badge:** Automatically switches preview alignment to RTL for `ur` and `ar`, confirming `Noto Nastaliq Urdu` / `Noto Sans Arabic` font availability.
  - **STT Requirement (Local / Subtitle-less Sources):** Uses existing platform subtitles (e.g., YouTube VTT/JSON) first when available. For local videos, TikTok, Instagram Reels, or any video without subtitles, calls the configured BYOK **Audio-to-Text (`stt_provider.dart`)** adapter (Groq Whisper, OpenAI Whisper, or Gemini multimodal audio upload). In Offline Heuristic mode with no subtitles present, the UI displays an explicit notice that Auto-Captions require existing subtitles or a configured STT provider instead of silently generating empty captions.
- **Watermark Section:**
  - **Mode:** `Off` | `Text (@Handle)` | `Image (PNG/WebP/JPG)` | `Both`.
  - **Text Input** (sanitized display text — rendered safely via **ASS overlay or pre-rendered PNG**, never `drawtext`, for full RTL/Indic/emoji fidelity).
  - **Pick Image Logo** → `clipCtrl.pickWatermarkImage()`.
  - **Position Grid (9-point or corners + center):** Top-Left, Top-Right, Bottom-Left, Bottom-Right, Top-Center, Bottom-Center.
  - **Opacity Slider:** `10%–100%` (default `70%`).
  - **Scale Slider:** `5%–30%` of frame width (default `14%`).
- **Manual Trim & Output:**
  - **Clip Title** (sanitized for filename safety), **Start (sec)**, **End (sec)** (validated `end > start`, `>= 1s`).
  - **Viral Caption & Hashtags Box** + `Generate Caption & Hashtags` (`clipCtrl.generateSocialMeta()`) + `Copy All` (`clipCtrl.copyEditorSocialMeta()`).

**D. Render Actions & Live Progress Panel:**
| Control / Button | Typed Controller Action | Behavior |
| --- | --- | --- |
| `Cut Local Video` | `clipCtrl.renderClip(fromUrl: false)` | Validates local input, disk space, trim bounds, builds composable filtergraph, runs FFmpeg, publishes output + `.srt` + `.meta.json` sidecar. |
| `Cut from Link` | `clipCtrl.renderClip(fromUrl: true)` | Resolves stream candidate (cached if available), handles pre-roll PTS seek, renders via FFmpeg, cleans temp files. |
| `Cancel` | `clipCtrl.cancelActiveRender()` | Immediately kills active FFmpeg/yt-dlp process tree, deletes partial outputs/temp assets, resets spinner. |
| `Open Output` *(on success)* | `libraryCtrl.openFile(lastOutputPath)` | Opens rendered clip in system player. |
| `Copy Caption & Hashtags` *(on success)* | `clipCtrl.copyLastRenderedSocialMeta()` | One-tap copy after render finishes. |

---

### 4.3 Screen 3: Library (`LibraryScreen`)
Local-first media manager reading exclusively from authorized app download/clip directories and MediaStore records.

- **Filter Tabs:** `All` | `Downloads` | `Clips` | `Audio`
- **Search Input** & **Sort Selector:** `Newest`, `Oldest`, `Largest`, `Name`.
- **Disk Usage Badge:** Shows used space by Bagamber ClipStudio + available free disk space warning if `< 500 MB`.

| Control / Button | Typed Controller Action | Behavior |
| --- | --- | --- |
| `Refresh` | `libraryCtrl.scanLibrary()` | Rescans authorized folders + MediaStore, drops stale missing entries. |
| `Open Folder` *(Windows)* | `libraryCtrl.openDownloadsFolder()` | Opens `Downloads/BagamberClipStudio` in File Explorer (safe native call). |
| `Select Mode` | `libraryCtrl.toggleMultiSelect()` | Enables checkboxes across cards. |
| `Share Selected` | `libraryCtrl.shareSelectedFiles()` | Multi-file native share sheet (`ACTION_SEND_MULTIPLE` on Android; reveal/copy paths on Windows). |
| `Share All Clips` | `libraryCtrl.shareAllClips()` | Shortcut for sharing clips in the `Clips` filter. |
| `Play / Open` *(per item)* | `libraryCtrl.openFile(itemId)` | Opens inline preview sheet or system player via `FileProvider` (Android) / shell execute safe path (Windows). |
| `Send to AI Clip` *(video)* | `routerCtrl.openAiClipWithLocalFile(path)` | Loads item into **AI Clip** local mode. |
| `Copy Caption & Tags` *(if sidecar exists)* | `libraryCtrl.copySidecarMeta(itemId)` | Copies generated title/caption/hashtags. |
| `Delete` *(per item / bulk)* | `libraryCtrl.deleteItems(ids)` | Confirmation modal → removes media + associated `.srt`/`.meta.json` sidecar safely. |

---

### 4.4 Screen 4: Settings (`SettingsScreen`)
Clean, transparent configuration with zero promotional clutter, zero phone/messaging links, and zero license/trial panels.

1. **Appearance:** Theme selector cards (`Midnight`, `Emerald`, `Royal Gold`, `Daylight`) → `settingsCtrl.setTheme(themeId)`.
2. **Downloads & Storage:**
   - Default Max Parallel Downloads (`1–4`) → `settingsCtrl.setMaxConcurrency(n)`.
   - Default Format/Quality selector → `settingsCtrl.setDefaultFormat(spec)`.
   - Authorized Output Path display + `Open Folder` *(Windows)* / `Check Storage Permission` *(Android)* → `settingsCtrl.requestStoragePermission()`.
   - Notification Permission Status *(Android 13+)* + `Enable Notifications` → `settingsCtrl.requestNotificationPermission()`.
3. **AI Studio Providers (Optional BYOK + Offline Fallback):**
   - Provider selector: `Offline Heuristic (Default — No Key)` | `Gemini` | `OpenAI` | `Groq` | `OpenAI-Compatible Custom Endpoint`.
   - API Key field (masked, stored **only** in Android Keystore / Windows Credential Manager) + `Save Key` (`settingsCtrl.saveProviderKey()`) + `Test Connection` (`settingsCtrl.testProviderConnection()`) + `Clear Key` (`settingsCtrl.clearProviderKey()`).
   - Optional Custom Base URL (HTTPS-only validation) for OpenAI-compatible local/self-hosted servers (e.g., localhost Whisper/Ollama allowed via explicit toggle).
4. **YouTube Optional Session Cookies:**
   - Status badge (`No Cookies` / `Cookies Loaded (count)`).
   - `Sign in (Browser View)` *(Android)* → `settingsCtrl.openYoutubeCookieSignIn()`.
   - `Import cookies.txt` → `settingsCtrl.importCookiesFile()` (validates Netscape format & size limit).
   - `Clear Cookies` → `settingsCtrl.clearCookies()`.
5. **Overlay & Caption Defaults:**
   - Default platform preset, default caption language, style, position, default watermark text/opacity/scale.
6. **Engine, Fonts & Diagnostics:**
   - Engine Status cards: `yt-dlp` version, `FFmpeg` build + `libass/HarfBuzz/FriBidi/libx264` check, `QuickJS` runtime, `Face Detector` model, Bundled RTL/Indic fonts (`Noto Nastaliq Urdu`, `Noto Sans Arabic`, `Noto Sans Devanagari`).
   - `Refresh Engine Check` → `settingsCtrl.checkEngineHealth()`.
   - `Update yt-dlp` → `settingsCtrl.updateYtDlp()` *(optional manual action, verifies HTTPS & checksum where supported)*.
   - `Clear Temp Cache` → `storageCtrl.purgeTempWorkspace()` (shows reclaimed MB).
   - `Export Redacted Debug Log` → `settingsCtrl.exportRedactedLog()` (keys, cookies, and personal user path prefixes redacted).
7. **Updates (Configurable):**
   - Release Manifest URL field (blank/disabled by default — zero hardcoded third-party URLs!).
   - `Save Endpoint` → `updaterCtrl.setManifestUrl(url)` (HTTPS-only validation).
   - `Check for Updates` → `updaterCtrl.checkNow()` (gracefully displays `Auto-update endpoint not configured` when blank).
8. **About:** `Bagamber ClipStudio` version, build ABI, open-source license attributions (`yt-dlp`, `FFmpeg`, `QuickJS`, `Noto Fonts`, `Flutter`).

---

## 5. Windows Desktop Ergonomics
- **Drag & Drop:** Dropping a video file onto **AI Clip** loads it immediately; dropping a URL string or `.txt` list onto **Download** enqueues/populates it.
- **Keyboard Shortcuts:**
  - `Ctrl+1..4`: Switch between `Download`, `AI Clip`, `Library`, `Settings`.
  - `Ctrl+V` (outside text inputs): Smart-paste URL into active screen.
  - `Ctrl+Enter`: Trigger primary action (`Download Now` / `Find Viral Hooks` / `Render Clip`).
  - `Escape`: Cancel active modal or prompt cancellation for running job.
  - `F5` / `Ctrl+R`: Refresh Library or metadata.
  - `Space`: Play/Pause inside Library video preview modal.
- **Window & Process Hygiene:** Closing the window while downloads/renders run prompts `Keep Running in Background / Cancel & Exit`; on exit confirmation, all child `yt-dlp` and `FFmpeg` process trees are terminated cleanly.

---

## 6. Error & Edge-Case Handling Matrix
| Scenario | User-Facing Actionable Message | System Behavior |
| --- | --- | --- |
| Invalid URL scheme (`file://`, `ftp://`, `javascript:`) | "Only http:// and https:// video links are supported." | Rejected before touching `yt-dlp`. |
| HTTP 429 rate limit | "Platform temporarily rate-limited requests. Retrying shortly…" | Exponential backoff (respect `Retry-After`), max 3 retries, clear manual Retry option. |
| Private / geo-blocked / age-gated video | "Video is private, geo-blocked, or requires sign-in cookies." | Suggests optional cookies import in Settings; no crash or hang. |
| Mid-download network drop | "Connection dropped. Tap Resume to continue from saved progress." | Preserves `.part` file, transitions cleanly to `PAUSED`/`FAILED`. |
| Low disk space (`< 2×` estimated size or `< 300 MB`) | "Not enough storage space (X MB free). Free space and retry." | Blocks render/download start before filling disk. |
| Missing audio track in video | "No audio track detected — auto-captions & BG audio mix disabled." | Renders cleanly without `-map 0:a` failure! |
| Corrupted stream / unsupported codec | "Source video stream could not be decoded cleanly." | Cleans temp files, shows codec hint from `ffprobe`. |
| Revoked Android storage/notification permission | "Permission required — tap to grant in Settings." | Graceful fallback banner; never crashes. |
| Windows Defender / temp-folder file lock | "Temp file locked by another process or antivirus. Retrying with new workspace." | Retries with unique UUID temp subfolder; clear message if still locked. |
| Special chars / quotes / colons / emojis in title or hook banner | Renders cleanly without failure | Temp paths use ASCII UUIDs; display text passes strict FFmpeg filtergraph & ASS escaping. |
| Child process hang / timeout | "Operation timed out and was stopped cleanly." | Process tree killed forcefully; UI returns to interactive state. |
| Unconfigured AI key | Switches cleanly to Offline Heuristic mode with subtle banner | App remains fully functional without any paid or external key. |
| No subtitles & no STT provider (local / TikTok / Reels) | "Auto-Captions require existing subtitles or a configured STT provider (Groq/OpenAI Whisper or Gemini) in Settings." | Never emits silent empty captions; video still renders cleanly if user proceeds without captions. |
