# LumaCore - Comprehensive Codebase Documentation

## Table of Contents
1. [Project Overview](#project-overview)
2. [Architecture & Design Patterns](#architecture--design-patterns)
3. [File Structure](#file-structure)
4. [Component Deep Dive](#component-deep-dive)
5. [Data Flow](#data-flow)
6. [State Management](#state-management)
7. [Key Technologies & APIs](#key-technologies--apis)
8. [User Interactions](#user-interactions)

---

## Project Overview

**LumaCore** is a macOS video inspection application built with SwiftUI and AVFoundation. The app provides users with the ability to:

- Load and play video files
- View detailed metadata about videos (duration, resolution, codec, FPS)
- Inspect track information (video, audio, subtitle tracks)
- Navigate through video content using a thumbnail strip
- Scrub through video timeline

### Key Features

| Feature | Description |
|---------|-------------|
| Video Playback | Uses AVPlayer for smooth video playback |
| Metadata Extraction | Extracts codec, resolution, duration, FPS from videos |
| Track Analysis | Identifies and displays all media tracks in a file |
| Thumbnail Generation | Creates visual timeline with 6 evenly spaced thumbnails |
| Timeline Scrubbing | Interactive slider for seeking to specific timestamps |

---

## Architecture & Design Patterns

### Architectural Pattern: MVVM (Model-View-ViewModel)

LumaCore follows the MVVM pattern with SwiftUI's declarative syntax:

```
┌─────────────┐     ┌──────────────────┐     ┌─────────────────┐
│   Views     │◄───►│  ViewModels      │◄───►│    Models       │
│ (SwiftUI)   │     │ (ObservableObject)│     │  (Data Structures)│
└─────────────┘     └──────────────────┘     └─────────────────┘
```

### Key Design Patterns Used

1. **Observable Object Pattern**: `VideoSessionManager` uses SwiftUI's `@Published` properties to notify views of state changes.

2. **Singleton/Shared State**: The session object is shared across all views using `@StateObject` and `@ObservedObject`.

3. **Representable Pattern**: `NSViewRepresentable` bridges UIKit/AppKit components (AVPlayerView) with SwiftUI.

4. **Async/Await Pattern**: Modern Swift concurrency for loading metadata, tracks, and thumbnails.

---

## File Structure

```
LumaCore/
├── LumaCoreApp.swift              # App entry point (@main struct)
├── ContentView.swift               # Main layout container
│
├── Core/
│   └── VideoSessionManager.swift  # Central state manager & video logic
│
├── Features/
│   ├── Player/
│   │   ├── EmptyPlayerView.swift      # Initial state view (no video loaded)
│   │   ├── PlaybackControlsView.swift # Play/pause, seek controls
│   │   └── VideoPlayerContainerView.swift # AVPlayer wrapper
│   │
│   ├── Thumbnails/
│   │   └── ThumbnailStripView.swift   # Horizontal thumbnail strip
│   │
│   └── Inspector/
│       └── InspectorPlaceHolderView.swift # Metadata display panel
│
├── Models/
│   ├── ThumbnailItem.swift    # Data model for thumbnails
│   ├── TrackInfo.swift        # Data model for media tracks
│   └── VideoFileInfo.swift    # Data model for video metadata
│
└── Assets.xcassets/           # App assets (icons, colors)
```

---

## Component Deep Dive

### 1. LumaCoreApp.swift

**Purpose**: Application entry point using SwiftUI's `@main` attribute.

**Key Code**:
```swift
struct LumaCoreApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}
```

This is the modern Swift approach to defining an app, replacing the old `@NSApplicationMain` pattern.

---

### 2. ContentView.swift

**Purpose**: Main application layout that orchestrates all feature views.

**Layout Structure**:
- **Left Panel (70%)**: Video player and controls
- **Right Panel (30%)**: Inspector panel with metadata

**Key Components**:
```swift
HStack {
    // Left: Player area
    VStack {
        VideoPlayerContainerView()  // Video display
        PlaybackControlsView()      // Controls
        ThumbnailStripView()        // Timeline thumbnails
    }
    
    // Right: Inspector panel
    InspectorPlaceholderView()
}
```

**Minimum Window Size**: `1100 x 700` pixels

---

### 3. VideoSessionManager.swift (Core)

**Purpose**: Central state management and video processing logic. This is the heart of the application.

#### Published Properties

| Property | Type | Description |
|----------|------|-------------|
| `selectedVideoURL` | URL? | Currently loaded video file path |
| `asset` | AVAsset? | AVFoundation asset wrapper for the video |
| `player` | AVPlayer? | Video player instance |
| `isPlaying` | Bool | Current playback state |
| `currentTime` | Double | Current playback position in seconds |
| `duration` | Double | Total video duration in seconds |
| `fileInfo` | VideoFileInfo? | Extracted metadata about the video |
| `tracks` | [TrackInfo] | All media tracks (video, audio, subtitle) |
| `thumbnails` | [ThumbnailItem] | Generated thumbnail images |
| `errorMessage` | String? | Error state for user feedback |
| `isScrubbing` | Bool | Flag to prevent updates during seek operations |

#### Key Methods

**`loadVideo(from url: URL)`**
- Loads a video file from the given URL
- Handles security-scoped resources (for files outside Documents)
- Creates AVAsset and AVPlayer instances
- Sets up periodic time observer for playback tracking
- Triggers async loading of metadata, tracks, and thumbnails

**`togglePlayPause()`**
- Toggles between play and pause states
- Updates `isPlaying` property to notify views

**`seek(to seconds: Double)`**
- Seeks the player to a specific timestamp
- Uses CMTime for precise time representation

**`loadMetadata(from asset:url:)`** (Async)
- Extracts video metadata including duration, resolution, codec, FPS
- Creates `VideoFileInfo` object with formatted data

**`loadTracks(from asset:)`** (Async)
- Loads all track types: video, audio, subtitle, text
- Identifies each track's properties and language codes
- Populates the `tracks` array

**`loadThumbnails(from asset:)`** (Async)
- Generates 6 evenly spaced thumbnails across the video duration
- Uses AVAssetImageGenerator for frame extraction
- Stores results in the `thumbnails` array

#### Helper Methods

| Method | Purpose |
|--------|---------|
| `generateImage(generator:time:)` | Extracts a single frame at a specific time |
| `extractLanguage(from track:)` | Gets language code from a track |
| `extractCodecName(from track:)` | Identifies video codec (H.264, HEVC, ProRes) |
| `fourCharCodeToString(_:)` | Converts FourCharCode to string representation |
| `formatDuration(_:)` | Formats seconds as MM:SS string |

---

### 4. VideoPlayerContainerView.swift

**Purpose**: Bridges AppKit's AVPlayerView with SwiftUI using NSViewRepresentable.

**Key Configuration**:
```swift
playerView.controlsStyle = .none           // Custom controls
playerView.showsSharingServiceButton = false
playerView.showsFrameSteppingButtons = false
playerView.showsFullScreenToggleButton = false
```

This creates a clean player view without default controls, allowing custom UI implementation.

---

### 5. PlaybackControlsView.swift

**Purpose**: Custom playback controls for the video player.

**Features**:
- **Slider Control**: Visual representation of timeline with seek functionality
- **Play/Pause Button**: Toggles playback state using SF Symbols
- **Time Display**: Shows current time / total duration in MM:SS format

**State Management**:
```swift
@State private var sliderValue: Double = 0
@State private var isDragging = Bool
```

The `isDragging` flag prevents the player from updating `currentTime` during manual seeks.

---

### 6. EmptyPlayerView.swift

**Purpose**: Initial state view when no video is loaded.

**Features**:
- Large video icon for visual feedback
- Descriptive text ("No Video Loaded")
- "Open Video" button that triggers file picker
- Uses `.fileImporter()` modifier for native file selection

**File Importer Configuration**:
```swift
.allowedContentTypes: [.movie]  // Only accepts movie files
```

---

### 7. ThumbnailStripView.swift

**Purpose**: Horizontal scrollable strip showing video thumbnails at key points.

**Layout Details**:
- Each thumbnail is 140x80 pixels (scaled to fit)
- Rounded corners with 8pt radius
- Time label below each thumbnail in MM:SS format
- Horizontal scrolling for videos with many thumbnails

---

### 8. InspectorPlaceHolderView.swift

**Purpose**: Right panel displaying video metadata and track information.

**Displayed Information**:
1. **File Info Section**:
   - File name
   - Asset loaded status
   - Duration (formatted)
   - Resolution (WxH)
   - Codec type
   - Frame rate

2. **Tracks Section**:
   - Video tracks with codec, resolution, FPS
   - Audio tracks with language codes
   - Subtitle tracks with language codes
   - Text tracks with language codes

3. **Error Display**: Shows any errors that occurred during loading

---

### 9. Data Models

#### ThumbnailItem.swift
```swift
struct ThumbnailItem: Identifiable {
    let id: UUID = UUID()
    let timeText: String      // Formatted timestamp (MM:SS)
    let image: NSImage        // Extracted frame
}
```

#### TrackInfo.swift
```swift
struct TrackInfo: Identifiable {
    let id = UUID()
    let type: String          // "Video", "Audio", "Subtitle", "Text"
    let description: String   // Detailed track information
}
```

#### VideoFileInfo.swift
```swift
struct VideoFileInfo {
    let fileName: String      // Original file name
    let durationText: String  // Formatted duration (MM:SS)
    let resolutionText: String // Resolution (WxH)
    let fpsText: String       // Frame rate
    let codecText: String     // Codec identifier
}
```

---

## Data Flow

### Video Loading Sequence

```mermaid
sequenceDiagram
    participant User
    participant EmptyView as EmptyPlayerView
    participant Session as VideoSessionManager
    participant AVFoundation as AVFoundation APIs
    
    User->>EmptyView: Click "Open Video"
    EmptyView->>User: Show file picker
    User->>EmptyView: Select video file
    EmptyView->>Session: loadVideo(from URL)
    
    Session->>AVFoundation: startAccessingSecurityScopedResource()
    Session->>AVFoundation: Create AVURLAsset
    Session->>AVFoundation: Create AVPlayerItem
    Session->>AVFoundation: Create AVPlayer
    
    Session->>AVFoundation: Add periodic time observer
    Session->>Session: loadMetadata(from:)
    Session->>Session: loadTracks(from:)
    Session->>Session: loadThumbnails(from:)
    
    Session-->>EmptyView: Update published properties
    EmptyView-->>User: Display video player with controls
```

### State Change Flow

```mermaid
graph LR
    A[Video Loaded] --> B[Metadata Extracted]
    B --> C[Tracks Analyzed]
    C --> D[Thumbnails Generated]
    D --> E[UI Updates]
    
    E --> F{User Action}
    F -->|Play/Pause| G[Toggle Playback State]
    F -->|Seek| H[Update currentTime]
    F -->|Thumbnail Click| I[Jump to timestamp]
```

---

## State Management

### Published Properties Flow

All state changes flow through `VideoSessionManager`:

1. **User Action** → View method call on session
2. **State Update** → `@Published` property modified
3. **UI Refresh** → SwiftUI automatically updates views observing the object

### Key Observers

| View | Observed Object |
|------|-----------------|
| ContentView | `VideoSessionManager` (via @StateObject) |
| VideoPlayerContainerView | `AVPlayer` instance |
| PlaybackControlsView | `VideoSessionManager` (via @ObservedObject) |
| EmptyPlayerView | `VideoSessionManager` (via @ObservedObject) |
| ThumbnailStripView | Array of thumbnails |
| InspectorPlaceholderView | `VideoSessionManager` (via @ObservedObject) |

---

## Key Technologies & APIs

### SwiftUI
- Declarative UI framework for macOS/iOS
- View composition with modifiers
- State management via property wrappers (`@State`, `@ObservedObject`, `@Published`)

### AVFoundation
- **AVPlayer**: Video playback engine
- **AVAsset**: Media file wrapper
- **AVAssetImageGenerator**: Thumbnail extraction
- **AVAssetTrack**: Track information access
- **CMTime**: Precise time representation for media

### AppKit Integration
- `NSViewRepresentable`: Bridge between SwiftUI and AppKit
- `NSImage`: Image handling on macOS
- File security-scoped resources for external files

---

## User Interactions

### Primary Interaction Flow

1. **Initial State**
   - User sees "No Video Loaded" screen
   - Clicks "Open Video" button
   - Native file picker appears

2. **Video Loading**
   - File is selected
   - Metadata extraction begins (async)
   - Progress indicators show loading state

3. **Playback Controls**
   - Click play/pause to toggle playback
   - Drag slider to seek within video
   - Click thumbnails to jump to specific times

4. **Inspector Panel**
   - View metadata about the loaded video
   - See all tracks and their properties
   - Review any errors that occurred during loading

### Keyboard & Mouse Interactions

| Action | Result |
|--------|--------|
| Click Play/Pause button | Toggle playback state |
| Drag slider thumb | Seek to new position |
| Click thumbnail strip | Jump to that timestamp |
| Scroll horizontally in thumbnails | View more/less thumbnails |

---

## Performance Considerations

1. **Async Operations**: All heavy lifting (metadata, tracks, thumbnails) happens asynchronously on background threads with results posted to the main thread.

2. **Time Observer Interval**: Set to 0.5 seconds for reasonable update frequency without excessive CPU usage.

3. **Thumbnail Count**: Fixed at 6 thumbnails to balance visual utility with memory/performance.

4. **Security-Scoped Resources**: Properly managed with `startAccessingSecurityScopedResource()` and `stopAccessingSecurityScopedResource()` for files outside the app's sandbox.

---

## Future Enhancement Opportunities

1. **Full-Screen Mode**: Add fullscreen toggle to player view
2. **Custom Controls Theme**: Allow user to customize control appearance
3. **Track Selection**: Enable switching between audio/subtitle tracks
4. **Zoom Thumbnails**: Click thumbnails for larger preview
5. **Export Metadata**: Save video metadata as JSON or text file
6. **Batch Processing**: Load and analyze multiple videos simultaneously
7. **Waveform Visualization**: Add audio waveform display alongside timeline

---

## Summary

LumaCore is a well-structured macOS application that demonstrates:
- Clean separation of concerns (Views, State, Models)
- Modern Swift concurrency patterns
- Effective use of AVFoundation for media processing
- SwiftUI's reactive programming model
- AppKit/SwiftUI interoperability

The codebase is modular and extensible, with each feature contained in its own file while sharing a common state management layer.