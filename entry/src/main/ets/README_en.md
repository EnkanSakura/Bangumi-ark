# ets

## Overview
ArkTS/ArkUI V2 source root of the `entry` HAP module, organized into clean MVVM layers separating constants/tokens, entry ability lifecycle, models/repository, infrastructure utilities, ViewModels, reusable/tab views, and navigation pages.

## Subdirectories & Boundaries
- [common](./common/README_en.md) - Read-only API/route/domain constants, HarmonyOS spacing/layout tokens, and light/dark `CustomTheme` presets with WCAG contrast calibration.
- [entryability](./entryability/README_en.md) - Stage-model `EntryAbility` entry point managing window full-screen immersion, cutout/avoid-area listeners, color mode, and storage bootstrap.
- [model](./model/README_en.md) - `@ObservedV2` settings models, Bangumi/Anitabi entity classes, route param types, and the stateless `BangumiRepository` API/HTML/cache facade.
- [utils](./utils/README_en.md) - HTML scraper, cookie-scoped HTTP client, immersive material/scroll-hide helpers, long-take transitions, ArkData preferences, proxy image loader, sandbox JSON cache, time formatting, and WebDAV/backup sync.
- [viewmodel](./viewmodel/README_en.md) - Global `AppSessionStore` singleton plus 12 feature ViewModels handling cache-first loading, request versioning, optimistic updates, and responsive breakpoint calculations.
- [views](./views/README_en.md) - Five primary tab views (`Discover`, `TimeCapsule`, `Progress`, `Rakuen`, `Timeline`) and shared UI widgets under [views/components](./views/components/README_en.md).
- [pages](./pages/README_en.md) - Root `HdsNavigation` shell (`Index.ets`) and 19 `router_map.json`-registered `HdsNavDestination` pages including `SubjectDetailPage`, `SettingsPage`, and `WebLoginPage`.
