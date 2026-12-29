# BangumiArk Architecture & Subdirectory Index

<p>
  <a href="./ARCHITECTURE.md">简体中文</a> | <strong>English</strong>
</p>

<p>
  <a href="../README_en.md">← Back to English README</a> |
  <a href="../README.md">简体中文 README</a> |
  <a href="../DESIGN.md">Design Spec (DESIGN.md)</a> |
  <a href="../AGENTS.md">Development Rules (AGENTS.md)</a>
</p>

This document describes the layered architecture, per-package contract entry points, global invariants, global side effects, and system verification workflow for BangumiArk.

```mermaid
flowchart LR
  Entry["EntryAbility"] --> Index["pages/Index (HdsNavigation)"]
  Index --> Tabs["views (5 Tab Views)"]
  Index --> Pages["pages (19 NavDestinations)"]
  Tabs --> Components["views/components"]
  Pages --> Components
  Tabs --> VM["viewmodel (AppSessionStore + 12 VMs)"]
  Pages --> VM
  VM --> Repo["model/BangumiRepository"]
  Repo --> Utils["utils (HTTP / HTML Parser / Cache / Preferences)"]
  Utils --> Bgm["Bangumi API & Web / Anitabi API"]
  Pages --> Sync["utils/WebDavSyncService"]
  Sync --> WebDAV["WebDAV / Clipboard / Sandbox File"]
```

## Subdirectories & System Boundaries
- [entry](../entry/README_en.md) - HarmonyOS `entry` HAP module root (housing `src/` production code and Hypium unit tests).
- [entry/src/main/ets/common](../entry/src/main/ets/common/README_en.md) - Global constants, API/route/domain enum metadata, spacing tokens, and WCAG contrast-calibrated theme palettes.
- [entry/src/main/ets/entryability](../entry/src/main/ets/entryability/README_en.md) - Stage-model `EntryAbility` lifecycle, full-screen window immersion, cutout avoidance, and storage bootstrap.
- [entry/src/main/ets/model](../entry/src/main/ets/model/README_en.md) - `@ObservedV2` settings models, Bangumi/Anitabi entities and route params, and stateless `BangumiRepository` facade.
- [entry/src/main/ets/utils](../entry/src/main/ets/utils/README_en.md) - HTML scraper, cookie-scoped `HttpClient`, immersive material/scroll-hide helpers, long-take transitions, `PreferencesStore`, `ProxyImageLoader`, `ResponseCacheStore`, time formatting, and `WebDavSyncService`.
- [entry/src/main/ets/viewmodel](../entry/src/main/ets/viewmodel/README_en.md) - `AppSessionStore` global singleton and 12 feature ViewModels (cache-first loading, request versioning, optimistic updates with rollback).
- [entry/src/main/ets/views](../entry/src/main/ets/views/README_en.md) - Five primary tab views; shared UI widgets live in [entry/src/main/ets/views/components](../entry/src/main/ets/views/components/README_en.md).
- [entry/src/main/ets/pages](../entry/src/main/ets/pages/README_en.md) - Root `Index.ets` navigation shell and 19 registered `HdsNavDestination` secondary pages.

> Chinese package contracts are stored as `README.md` alongside each directory's `README_en.md`.

## Global Invariants
- **Tech Stack**: Strictly uses ArkTS / ArkUI V2 decorators and official `@kit.UIDesignKit` controls; mixing V1 and V2 state decorators is prohibited.
- **Single Source of Truth for Versioning**: `AppScope/app.json5` is the authoritative version source; Hvigor injects `BuildProfile.VERSION_NAME` / `VERSION_CODE` into `ApiConstants` and root [hvigorfile.ts](../hvigorfile.ts) synchronizes `entry/oh-package.json5` and the HAP artifact name automatically.
- **Security & Proxy Isolation**: Default proxy config is `127.0.0.1:7890` with `proxyEnabled = false` (`10.0.2.2` must never be hardcoded); `Cookie` headers are restricted to `https://bgm.tv/`, `https://bangumi.tv/`, and `https://chii.in/` and never logged; `ArkWeb` keeps `setWebDebuggingAccess` disabled.
- **Cache-First Resilience**: Core lists, channels, and detail pages render placeholders and cached payloads immediately on entry, refresh silently in the background, and preserve existing data offline or when an individual endpoint fails.
- **Window & Safe Areas**: Full-screen layout (`setWindowLayoutFullScreen(true)`) is enabled app-wide without hiding system avoid areas; all `HdsNavigation` / `HdsNavDestination` pages avoid status bars, navigation indicators, and side cutouts.

## Global Side Effects
- **Networking**: Requests `https://api.bgm.tv`, the user-selected Bangumi domain (`bgm.tv` / `bangumi.tv` / `chii.in`), `https://api.anitabi.cn`, and user-configured WebDAV servers, with optional `http.HttpProxy` and `User-Agent` injection.
- **Local Storage**: ArkData `Preferences` (`'bangumi_hmos_prefs'`: token, cookies, settings, local tracking, search history, WebDAV config) and sandbox file caches (`${filesDir}/bgm_response_cache/*.json`, `${filesDir}/bangumi_hmos_backup.json`).
- **System Capabilities**: Clipboard read/write (JSON backup), haptic vibration (episode grid toggle), system color mode and bar styling sync, external browser launch (`startAbility`), and `hilog` (domain `0x0B60`).

## System Verification
- **Static Pitfall Scan**: `node .agents/skills/hmos-arkui-develop-skill/scripts/trap_scan.mjs` (requires local skill; target: 0 hits)
- **Signed Build**: `hvigorw assembleHap`
- **Local Unit Tests**: DevEco Studio Local Test (`@ohos/hypium`) on `entry/src/test/BangumiUnit.test.ets` (currently 23 tests)
- **Static Linting**: DevEco Studio CodeLinter (target: 0 errors / 0 warnings)
- **Device Verification**: Local emulator only (`127.0.0.1:*`) by default, running targeted UI / light-dark / multi-device checks matching the change scope.
