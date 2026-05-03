# LumaCore

<p align="center">
  <img src="LumaCore/Assets.xcassets/AppIcon.appiconset/AppIcon-AppStore-1024.png" alt="LumaCore app icon" width="120" height="120" />
</p>

macOS app for working with video: inspect playback and streams, export GIFs, trim and join clips, and manage timeline markers with optional project save/load.

## Playback, streaming, and media pipeline

LumaCore is a **native macOS client** around **AVFoundation** / **AVPlayer** for inspecting how media actually behaves on the wire and on disk: **on-demand (VOD)** files, **HTTP Live Streaming (HLS)** and other **direct `http(s)`** sources, and typical **container** / **codec** combinations you see in **OTT**, **broadcast**, and **online video** stacks.

The analysis workspace emphasizes **client-side playback quality**: **buffer health** and **ahead-of-playhead** window, **adaptive bitrate (ABR)** cues (**indicated** vs **observed** throughput where the access log exposes them), **stall** / **rebuffering** risk heuristics, **dropped video frames**, and timeline-accurate charts—useful when reasoning about **QoE**, **CDN** delivery, **packaging** / **transmuxing** issues, and **player** regressions next to **encoding** or **origin** changes. **SwiftUI** surfaces that data without pretending to be a full **origin server** or **packager**; it complements **ffprobe**, **mediainfo**, and **encoder** dashboards by staying close to the **end-user playback path**.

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
