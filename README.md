# LumaCore

<p align="center">
  <img src="LumaCore/Assets.xcassets/AppIcon.appiconset/AppIcon-AppStore-1024.png" alt="LumaCore app icon" width="120" height="120" />
</p>

macOS app for working with video: inspect playback and streams, export GIFs, trim and join clips, and manage timeline markers with optional project save/load.

## Streaming & media engineering (career relevance)

This codebase is meant to align with roles at **streaming and OTT companies** (e.g. **Netflix**, **Disney+**, **Amazon Prime Video**, **YouTube**, **Apple TV+**, **Twitch**, **Spotify**, **broadcast** / **MVPD** platforms) and vendors who ship **video players**, **encoders**, or **CDN**-adjacent tooling.

**Themes the project touches:** **VOD** and **live-style** playback, **HTTP Live Streaming (HLS)** and direct **http(s)** media URLs, **adaptive bitrate** signals (manifest vs observed bitrate), **buffering** / **rebuffering** risk, **dropped frames**, **QoE**-style diagnostics, **AVFoundation** / **AVPlayer**, **Swift** / **SwiftUI**, **macOS** desktop UX, **trim/export** workflows, and **GIF** / offline derivative media—i.e. the same problem family as **playback clients**, **encoding QA**, **streaming experimentation**, and **media pipeline** validation.

## Features

- **Home** — Tool picker with themed UI; pick an accent theme from the sidebar menu.
- **Analysis** — Open local files (many container types) or paste a **direct** `http(s)` stream URL (for example an HLS `.m3u8` or progressive `.mp4`). Live buffer and bitrate-style metrics with overlaid charts under the player; markers, thumbnails, auto chapters, and JSON project export.
- **To GIF** — Convert a video to GIF with quality and resolution controls, estimates, cancelable export, and progress.
- **Trim & Join** — Cut a range and join clips.

Menu shortcuts include **Navigate → Home** and **Project → Open/Save** where applicable.

## Requirements

- **Xcode** and **macOS** matching the repository’s deployment target (see `LumaCore.xcodeproj` → `MACOSX_DEPLOYMENT_TARGET`).
- Apple Developer signing for distribution outside your own machine.

## Build and run

1. Open `LumaCore.xcodeproj` in Xcode.
2. Select the **LumaCore** scheme and a **My Mac** destination.
3. **Product → Run** (⌘R).

Tests: **LumaCore** scheme includes unit and UI test targets you can run from Xcode.

## Stream URLs

Paste URLs that point **straight at media** (playlist or file). Normal website links for Twitch, YouTube, etc. are pages in a browser, not stream endpoints, and will not load in the player.

## Repository layout

| Path | Role |
|------|------|
| `LumaCore/` | App sources (SwiftUI views, `Core`, `Features`, `Models`, `Theme`) |
| `LumaCore/Assets.xcassets/AppIcon.appiconset/` | App icon (all macOS sizes + 1024 for catalog / README) |
| `LumaCoreTests/` | Unit tests |
| `LumaCoreUITests/` | UI tests |
| `LumaCore.xcodeproj/` | Xcode project |

## App icon

The icon in `Assets.xcassets` is generated artwork (glow / “luma” motif on a dark gradient). Swap PNGs in `AppIcon.appiconset` and keep `Contents.json` in sync if you redesign.

## License

This project is licensed under the Apache License 2.0 — see [`LICENSE`](LICENSE).
