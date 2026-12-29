<div align="center">

<img src="https://github.com/user-attachments/assets/b48a56bd-b554-4838-93f6-811e1f3fd5b8" alt="BangumiArk Banner" width="100%" />

# BangumiArk

**A native [Bangumi](https://bgm.tv/) client built for HarmonyOS API 26**

<p>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/releases">
    <img src="https://img.shields.io/github/v/release/EnkanSakura/Bangumi-ark?style=flat-square&label=Release&color=F09199" alt="Release" />
  </a>
  <img src="https://img.shields.io/badge/Version-0.2.0-F09199?style=flat-square" alt="Version 0.2.0" />
  <img src="https://img.shields.io/badge/HarmonyOS-API%2026-0A59F7?style=flat-square" alt="HarmonyOS API 26" />
  <img src="https://img.shields.io/badge/ArkTS-ArkUI%20V2-317AF7?style=flat-square" alt="ArkUI V2" />
  <a href="./LICENSE">
    <img src="https://img.shields.io/badge/License-MITNC--1.1-6E56CF?style=flat-square" alt="License MITNC-1.1" />
  </a>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/stargazers">
    <img src="https://img.shields.io/github/stars/EnkanSakura/Bangumi-ark?style=flat-square&color=E3791E" alt="GitHub Stars" />
  </a>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/issues">
    <img src="https://img.shields.io/github/issues/EnkanSakura/Bangumi-ark?style=flat-square&color=19A97E" alt="GitHub Issues" />
  </a>
  <a href="https://github.com/EnkanSakura/Bangumi-ark/commits/main">
    <img src="https://img.shields.io/github/last-commit/EnkanSakura/Bangumi-ark?style=flat-square&label=Last%20Commit" alt="Last Commit" />
  </a>
</p>

<p>
  <a href="./README.md">简体中文</a> | <strong>English</strong>
</p>

<p>
  <a href="#introduction">Introduction</a> ·
  <a href="#download--installation">Download &amp; Installation</a> ·
  <a href="#features">Features</a> ·
  <a href="#changelog">Changelog</a> ·
  <a href="./docs/ARCHITECTURE_en.md">Architecture</a> ·
  <a href="#development">Development</a> ·
  <a href="#acknowledgements">Acknowledgements</a> ·
  <a href="#disclaimer">Disclaimer</a>
</p>

</div>

---

## Introduction

**BangumiArk** (bundle name: `top.myon.BangumiArk`) is a native [Bangumi](https://bgm.tv/) client built for **HarmonyOS API 26**, targeting `phone` ~~, `tablet`, and `2in1` PC devices~~.

The app is built entirely with native **ArkTS / ArkUI V2** and the official `@kit.UIDesignKit` component system, featuring immersive light-sensing materials and long-take card transitions.

## Download & Installation

### GitHub Releases

- Releases page: [GitHub Releases](https://github.com/EnkanSakura/Bangumi-ark/releases)
- Build artifact names are generated automatically by root [hvigorfile.ts](./hvigorfile.ts) from `versionName` in [AppScope/app.json5](./AppScope/app.json5).

### Build from Source

1. Install **DevEco Studio** and CLI tools (`hvigorw`, `hdc`) supporting **HarmonyOS API 26** (`26.0.0` / `26.0.1`).
2. Clone the repository, open it in DevEco Studio, and configure your own signing certificates.
3. Build and install onto a connected local emulator or physical device.

---

## Features

### Primary Tabs

| Tab | Module | Core Capabilities |
| --- | --- | --- |
| **Discover** | `DiscoverTabView` | Daily broadcast poster shelf, customizable 10-item basic function grid (columns, order, visibility), and horizontal featured carousels per channel |
| **Time Capsule** | `TimeCapsuleTabView` | `All` / `Friends` / `Mine` scope filtering × 10 feed categories (sayings, collections, progress, blogs, etc.) |
| **Progress** | `ProgressTabView` | 5-state episode progress grid when signed in, supporting single-tap toggle and long-press episode actions |
| **Rakuen** | `RakuenTabView` | 4-channel community topic stream (group / subject / episode / character & person) with real-time keyword search |
| **Timeline / Mine** | `TimelineTabView` | Profile banner with cloud collection matrix (signed in) or local tracked archive (guest mode) |

### Secondary Routes (`router_map.json`)

- **Subject & Entity Details**: Subject detail (single-column / dual-pane 9 independent sections, rating dispersion, Anitabi pilgrimage landmarks, 4 independent half-modal sheets and blog/topic side readers), episode discussion, character detail, and person / staff detail
- **Browse & Discovery**: Channel aggregation (featured rank / recent friends / latest blogs / latest topics / tags), rankings, seasonal anime, catalog list & detail, annual yearbook, tag cloud & tag browser, blog list & detail, group list & detail, global subject search, and topic detail
- **Account & Settings**: Embedded `ArkWeb` cookie login sync page (`WebLoginPage`) and searchable grouped settings (`SettingsPage`, 15 category sheets with labels strictly stacked above interactive controls)

### Experience Enhancements

- **Immersive Material & Live Theming**: Full-screen layout respecting system safe areas, native title bar and floating tab bar auto-hiding on scroll, and custom theme colors.
- **Multi-Device Responsiveness**: Floating bottom tab bar on narrow screens, scrollable immersive side navigation avoiding display cutouts on wide screens, dual-pane subject detail layout, and side drawer sheet support on large screens.
- **Cache-First & Weak-Network Resilience**: Core lists, channels, and detail pages persist JSON payloads in sandbox storage, show placeholders and cached data immediately on entry, refresh silently in the background, and preserve existing content when offline or when individual endpoints fail.
- **Backup Sync & Proxy Configuration**: JSON import/export, WebDAV sync, optional manual HTTP proxy configuration, multi-domain switching (`bgm.tv` / `bangumi.tv` / `chii.in`), and connectivity diagnostics.

For UI design guidelines, see [DESIGN.md](./DESIGN.md).

## Changelog

Current app version: **`0.2.0`** (`versionCode: 200000`, sourced solely from [AppScope/app.json5](./AppScope/app.json5)). For complete net changes, see [CHANGELOG.md](./CHANGELOG.md).

## Development

For architecture layers, subdirectory contracts, global invariants, and system verification workflows, see [docs/ARCHITECTURE.md](./docs/ARCHITECTURE_en.md). Development rules and verification discipline are documented in [AGENTS.md](./AGENTS.md). Below are the **Agent Skills, MCP, and official documentation entry points** used during development (the local `.agents/` directory is gitignored and kept locally only):

### Core Skill Source Repositories

- [`HarmonyOS_Skills/harmonyos-agent-skills`](https://gitcode.com/HarmonyOS_Skills/harmonyos-agent-skills)
- [`xiaowu5255/harmonyos-skills`](https://github.com/xiaowu5255/harmonyos-skills)
- [`open-deveco/arkts-error-solution-skills`](https://github.com/open-deveco/arkts-error-solution-skills)
- [`open-deveco/arkts-deprecated-api-solutions-skills`](https://github.com/open-deveco/arkts-deprecated-api-solutions-skills)

> Daily `.ets` development, build troubleshooting, CodeLinter scans, ArkUI pitfall checks (`trap_scan.mjs`), and Hypium / UI verification rely on the specifications and scripts provided by these skill repositories.

### MCP & Official Documentation Index

- **HarmonyOS Developer Knowledge MCP docs**: [hosknowledgemcp setup guide](https://developer.huawei.com/consumer/cn/doc/start/hosknowledgemcp-0000002664603963#section1310314718156) (`harmonyos_developer_knowledge` / `harmonyosmcp`, paired with `deveco-mcp` for build and debug workflows)
- **Official `llms.txt` documentation index**: [HarmonyOS developer docs llms.txt](https://developer.huawei.com/consumer/cn/doc/start/llms-0000002670606713#section946381675917)

---

## Acknowledgements

- Information architecture and module organization draw inspiration from the open-source project **[czy0729/Bangumi](https://github.com/czy0729/Bangumi)**.
- Bangumi API **[bangumi-api](https://github.com/bangumi/api)**
- Anime pilgrimage landmark data is provided by **[Anitabi](https://www.anitabi.cn/)**.

Sincere thanks to all authors and contributors.

## Disclaimer

- All data displayed in this project comes from third-party websites. This app does not provide any media downloading, direct playback, or data modification features.
- This project promises not to store any third-party user information on external servers controlled by the author.
- Source code is provided for learning and exchange only and must not be used for commercial purposes. Please contact the author regarding any infringement concerns.
- Licensed under [MIT + No Capture License (MITNC-1.1)](./LICENSE) (`LicenseRef-MITNC-1.1`).
