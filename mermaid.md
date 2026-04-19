# LumaCore - Architecture Diagrams & Detailed Code Structure

## Table of Contents
1. [System Architecture](#system-architecture)
2. [Component Relationships](#component-relationships)
3. [Data Flow Diagrams](#data-flow-diagrams)
4. [State Management Flow](#state-management-flow)
5. [Detailed Code Structure](#detailed-code-structure)

---

## System Architecture

### High-Level Architecture Diagram

```mermaid
graph TB
    subgraph "User Interface Layer"
        A[ContentView] --> B[VideoPlayerContainerView]
        A --> C[PlaybackControlsView]
        A --> D[EmptyPlayerView]
        A --> E[ThumbnailStripView]
        A --> F[InspectorPlaceholderView]
    end
    
    subgraph "State Management Layer"
        G[VideoSessionManager<br/>@ObservableObject]
    end
    
    subgraph "Data Models"
        H[VideoFileInfo]
        I[TrackInfo]
        J[ThumbnailItem]
    end
    
    subgraph "AVFoundation Core"
        K[AVPlayer]
        L[AVAsset]
        M[AVAssetImageGenerator]
        N[AVAssetTrack]
    end
    
    B --> G
    C --> G
    D --> G
    E -.-> J
    F --> G
    G --> H
    G --> I
    G --> J
    G --> K
    G --> L
```

---

## Component Relationships

### View Dependency Graph

```mermaid
graph LR
    subgraph "Entry Point"
        A[LumaCoreApp.swift]
    end
    
    subgraph "Main Container"
        B[ContentView.swift]
    end
    
    subgraph "Player Features"
        C[VideoPlayerContainerView.swift]
        D[PlaybackControlsView.swift]
        E[EmptyPlayerView.swift]
    end
    
    subgraph "Thumbnail Feature"
        F[ThumbnailStripView.swift]
    end
    
    subgraph "Inspector Feature"
        G[InspectorPlaceholderView.swift]
    end
    
    A --> B
    B --> C
    B --> D
    B --> E
    B --> F
    B --> G
```

### State Ownership Diagram

```mermaid
graph TB
    subgraph "State Owner"
        SM[VideoSessionManager<br/>@MainActor]
    end
    
    subgraph "Published Properties"
        P1[selectedVideoURL: URL?]
        P2[asset: AVAsset?]
        P3[player: AVPlayer?]
        P4[isPlaying: Bool]
        P5[currentTime: Double]
        P6[duration: Double]
        P7[fileInfo: VideoFileInfo?]
        P8[tracks: [TrackInfo]]
        P9[thumbnails: [ThumbnailItem]]
        P10[errorMessage: String?]
        P11[isScrubbing: Bool]
    end
    
    subgraph "Views Observing State"
        V1[ContentView<br/>@StateObject]
        V2[PlaybackControlsView<br/>@ObservedObject]
        V3[EmptyPlayerView<br/>@ObservedObject]
        V4[InspectorPlaceholderView<br/>@ObservedObject]
    end
    
    SM --> P1
    SM --> P2
    SM --> P3
    SM --> P4
    SM --> P5
    SM --> P6
    SM --> P7
    SM --> P8
    SM --> P9
    SM --> P10
    SM --> P11
    
    V1 -.-> SM
    V2 -.-> SM
    V3 -.-> SM
    V4 -.-> SM
```

---

## Data Flow Diagrams

### Video Loading Sequence

```mermaid
sequenceDiagram
    actor User
    participant EV as EmptyPlayerView
    participant VM as VideoSessionManager
    participant AVF as AVFoundation<br/>APIs
    
    Note over User,AVF: Phase 1: File Selection
    User->>EV: Click "Open Video" button
    EV->>User: Present file picker (.movie)
    User->>EV: Select video file (URL)
    
    Note over User,AVF: Phase 2: Player Setup
    EV->>VM: loadVideo(from url:)
    VM->>AVF: startAccessingSecurityScopedResource()
    VM->>AVF: AVURLAsset(url: url)
    VM->>AVF: AVPlayerItem(asset: asset)
    VM->>AVF: AVPlayer(playerItem: item)
    
    Note over User,AVF: Phase 3: Time Observer Setup
    VM->>AVF: addPeriodicTimeObserver<br/>(interval: 0.5s)
    AVF-->>VM: Periodic updates (currentTime)
    
    Note over User,AVF: Phase 4: Async Data Loading
    VM->>VM: loadMetadata(from:asset:url:)
    VM->>VM: loadTracks(from:asset)
    VM->>VM: loadThumbnails(from:asset)
    
    Note over User,AVF: Phase 5: UI Update
    VM-->>EV: Published properties updated
    EV-->>User: Display player with metadata
```

### Playback Control Flow

```mermaid
graph TD
    A[User clicks Play/Pause] --> B{isPlaying?}
    B -->|Yes| C[player.pause()]
    B -->|No| D[player.play()]
    C --> E[set isPlaying = false]
    D --> F[set isPlaying = true]
    E --> G[Notify views via @Published]
    F --> G
    
    H[User drags slider] --> I{Editing?}
    I -->|Start| J[set isScrubbing = true]
    I -->|End| K[seek to sliderValue]
    J --> L[update currentTime in UI only]
    K --> M[player.seek(to: time)]
```

### Thumbnail Generation Flow

```mermaid
flowchart TD
    A[loadThumbnails from asset] --> B{duration is finite?}
    B -->|No| C[Return early]
    B -->|Yes| D[Create AVAssetImageGenerator]
    
    D --> E[Set thumbnailCount = 6]
    E --> F[For each index 0-5]
    
    F --> G{Calculate progress}
    G --> H[progress = index / 5]
    H --> I[seconds = totalSeconds * progress]
    I --> J[CMTime(seconds: seconds)]
    
    J --> K[generateImage generator:time:]
    K --> L{CGImage generated?}
    L -->|Yes| M[Create NSImage from CGImage]
    L -->|No| N[Skip this frame]
    
    M --> O[Create ThumbnailItem<br/>with timeText & image]
    O --> P[Append to thumbnails array]
    N --> F
    
    P --> Q{More frames?}
    Q -->|Yes| F
    Q -->|No| R[Set published property<br/>thumbnails = generated]
```

---

## State Management Flow

### Published Property Dependencies

```mermaid
graph TB
    subgraph "VideoSessionManager Properties"
        P1[selectedVideoURL]
        P2[asset]
        P3[player]
        P4[isPlaying]
        P5[currentTime]
        P6[duration]
        P7[fileInfo]
        P8[tracks]
        P9[thumbnails]
        P10[errorMessage]
        P11[isScrubbing]
    end
    
    subgraph "Methods that Modify State"
        M1[loadVideo from:]
        M2[togglePlayPause]
        M3[seek to:]
        M4[loadMetadata]
        M5[loadTracks]
        M6[loadThumbnails]
    end
    
    M1 --> P1 & P2 & P3 & P7 & P8 & P9 & P10
    M2 --> P4
    M3 --> P5
    M4 --> P6 & P7
    M5 --> P8
    M6 --> P9
```

### View-State Binding Diagram

```mermaid
graph LR
    subgraph "Views"
        V1[ContentView]
        V2[PlaybackControlsView]
        V3[EmptyPlayerView]
        V4[InspectorPlaceholderView]
    end
    
    subgraph "State Properties"
        S1[player: AVPlayer?]
        S2[isPlaying: Bool]
        S3[currentTime: Double]
        S4[duration: Double]
        S5[fileInfo: VideoFileInfo?]
        S6[tracks: [TrackInfo]]
        S7[thumbnails: [ThumbnailItem]]
    end
    
    V1 -->|reads| S1 & S2 & S3 & S4 & S5 & S6 & S7
    V2 -->|reads/writes| S2 & S3 & S4
    V3 -->|writes| S1
    V4 -->|reads| S5 & S6 & S7
```

---

## Detailed Code Structure

### VideoSessionManager.swift - Complete Method Breakdown

#### Class Declaration and Properties (Lines 13-26)

```swift
@MainActor
final class VideoSessionManager: ObservableObject {
    @Published var selectedVideoURL: URL? = nil
    @Published var asset: AVAsset? = nil
    @Published var player: AVPlayer? = nil
    @Published var isPlaying: Bool = false
    @Published var currentTime: Double = 0
    @Published var duration: Double = 0
    @Published var fileInfo: VideoFileInfo? = nil
    @Published var tracks: [TrackInfo] = []
    @Published var thumbnails: [ThumbnailItem] = []
    @Published var errorMessage: String? = nil
    @Published var isScrubbing: Bool = false
}
```

**Key Points**:
- `@MainActor`: All properties and methods run on the main thread for UI consistency
- `final class`: Prevents subclassing (state manager should be single source of truth)
- `ObservableObject`: Enables SwiftUI's reactive updates via `@Published`

#### loadVideo Method (Lines 27-65)

```swift
func loadVideo(from url: URL) {
    // Reset state
    selectedVideoURL = url
    fileInfo = nil
    tracks = []
    errorMessage = nil
    asset = nil
    player = nil
    
    Task {
        // Security-scoped resource handling
        let didAccess = url.startAccessingSecurityScopedResource()
        defer {
            if didAccess {
                url.stopAccessingSecurityScopedResource()
            }
        }
        
        // Create AVFoundation objects
        let asset = AVURLAsset(url: url)
        let playerItem = AVPlayerItem(asset: asset)
        let player = AVPlayer(playerItem: playerItem)
        self.asset = asset
        self.player = player
        
        // Load duration synchronously
        let duration = try? await asset.load(.duration)
        self.duration = CMTimeGetSeconds(duration ?? .zero)
        
        // Set up periodic time observer (0.5s intervals)
        let interval = CMTime(seconds: 0.5, preferredTimescale: 600)
        player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = CMTimeGetSeconds(time)
            DispatchQueue.main.async {
                guard let self else { return }
                if !self.isScrubbing {
                    self.currentTime = seconds
                }
            }
        }
        
        // Async data loading
        await loadMetadata(from: asset, url: url)
        await loadTracks(from: asset)
        await loadThumbnails(from: asset)
    }
}
```

**Key Points**:
- Uses `Task` for async/await concurrency
- Security-scoped resources allow access to files outside app sandbox
- Time observer interval of 0.5s balances accuracy and performance
- `[weak self]` prevents retain cycles in closure

#### togglePlayPause Method (Lines 67-77)

```swift
func togglePlayPause() {
    guard let player else { return }
    
    if isPlaying {
        player.pause()
    } else {
        player.play()
    }
    
    isPlaying.toggle()
}
```

#### seek Method (Lines 79-84)

```swift
func seek(to seconds: Double) {
    guard let player else { return }
    
    let time = CMTime(seconds: seconds, preferredTimescale: 600)
    player.seek(to: time)
}
```

#### loadMetadata Method (Lines 86-117)

```swift
private func loadMetadata(from asset: AVAsset, url: URL) async {
    do {
        let duration = try await asset.load(.duration)
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        
        guard let firstVideoTrack = videoTracks.first else {
            errorMessage = "No video track found"
            return
        }
        
        // Extract video properties
        let naturalSize = try await firstVideoTrack.load(.naturalSize)
        let frameRate = try await firstVideoTrack.load(.nominalFrameRate)
        let codecText = await extractCodecName(from: firstVideoTrack)
        
        // Format values for display
        let seconds = CMTimeGetSeconds(duration)
        let durationText = formatDuration(seconds)
        let resolutionText = "\(Int(naturalSize.width)) × \(Int(naturalSize.height))"
        let fpsText = frameRate > 0 ? String(format: "%.2f fps", frameRate) : "—"
        
        // Create and store file info
        fileInfo = VideoFileInfo(
            fileName: url.lastPathComponent,
            durationText: durationText,
            resolutionText: resolutionText,
            fpsText: fpsText,
            codecText: codecText
        )
    } catch {
        errorMessage = "Failed to load video metadata: \(error.localizedDescription)"
    }
}
```

#### loadTracks Method (Lines 119-157)

```swift
private func loadTracks(from asset: AVAsset) async {
    var loadedTracks: [TrackInfo] = []
    
    do {
        // Load all track types
        let videoTracks = try await asset.loadTracks(withMediaType: .video)
        let audioTracks = try await asset.loadTracks(withMediaType: .audio)
        let subtitleTracks = try await asset.loadTracks(withMediaType: .subtitle)
        let textTracks = try await asset.loadTracks(withMediaType: .text)
        
        // Process video tracks
        for track in videoTracks {
            let naturalSize = try await track.load(.naturalSize)
            let frameRate = try await track.load(.nominalFrameRate)
            let codec = await extractCodecName(from: track)
            
            let description = "\(codec) • \(Int(naturalSize.width))×\(Int(naturalSize.height)) • \(String(format: "%.2f", frameRate)) fps"
            loadedTracks.append(TrackInfo(type: "Video", description: description))
        }
        
        // Process audio tracks
        for track in audioTracks {
            let language = await extractLanguage(from: track)
            loadedTracks.append(TrackInfo(type: "Audio", description: language))
        }
        
        // Process subtitle tracks
        for track in subtitleTracks {
            let language = await extractLanguage(from: track)
            loadedTracks.append(TrackInfo(type: "Subtitle", description: language))
        }
        
        // Process text tracks
        for track in textTracks {
            let language = await extractLanguage(from: track)
            loadedTracks.append(TrackInfo(type: "Text", description: language))
        }
        
        tracks = loadedTracks
    } catch {
        errorMessage = "Failed to load track information: \(error.localizedDescription)"
    }
}
```

#### loadThumbnails Method (Lines 159-193)

```swift
private func loadThumbnails(from asset: AVAsset) async {
    do {
        let duration = try await asset.load(.duration)
        let totalSeconds = CMTimeGetSeconds(duration)
        
        guard totalSeconds.isFinite, totalSeconds > 0 else {
            return
        }
        
        // Configure image generator
        let generator = AVAssetImageGenerator(asset: asset)
        generator.appliesPreferredTrackTransform = true
        
        // Generate exactly 6 thumbnails evenly spaced
        let thumbnailCount = 6
        var generated: [ThumbnailItem] = []

        for index in 0..<thumbnailCount {
            let progress = Double(index) / Double(thumbnailCount - 1)
            let seconds = totalSeconds * progress
            let time = CMTime(seconds: seconds, preferredTimescale: 600)

            if let image = await generateImage(generator: generator, time: time) {
                let item = ThumbnailItem(
                    timeText: formatDuration(seconds),
                    image: image
                )
                generated.append(item)
            }
        }

        thumbnails = generated
    } catch {
        errorMessage = "Failed to generate thumbnails: \(error.localizedDescription)"
    }
}
```

#### Helper Methods Summary

| Method | Lines | Purpose |
|--------|-------|---------|
| `generateImage(generator:time:)` | 195-211 | Extracts single frame using continuation pattern |
| `extractLanguage(from track:)` | 213-223 | Gets language code from track metadata |
| `extractCodecName(from track:)` | 225-248 | Identifies video codec type (H.264, HEVC, ProRes) |
| `fourCharCodeToString(_:)` | 250-260 | Converts FourCharCode to readable string |
| `formatDuration(_:)` | 262-270 | Formats seconds as MM:SS string |

---

### View Components - Detailed Structure

#### ContentView.swift (Lines 1-38)

```swift
import SwiftUI

struct ContentView: View {
    @StateObject private var session = VideoSessionManager()
    
    var body: some View {
        HStack(spacing: 0) {
            // Left panel - Player area
            VStack(spacing: 0) {
                Group {
                    if let player = session.player {
                        VideoPlayerContainerView(player: player)
                        PlaybackControlsView(session: session)
                    } else {
                        EmptyPlayerView(session: session)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                
                Divider()
                
                // Show thumbnails if available
                if !session.thumbnails.isEmpty {
                    ThumbnailStripView(thumbnails: session.thumbnails)
                        .frame(height: 130)
                        .background(.background)
                }
            }
            
            Divider()
            
            // Right panel - Inspector
            InspectorPlaceholderView(session: session)
        }
        .frame(minWidth: 1100, minHeight: 700)
    }
}
```

#### VideoPlayerContainerView.swift (Lines 1-31)

```swift
import SwiftUI
import AVKit

struct VideoPlayerContainerView: NSViewRepresentable {
    let player: AVPlayer
    
    func makeNSView(context: Context) -> AVPlayerView {
        let playerView = AVPlayerView()
        playerView.player = player
        // Disable default controls for custom UI
        playerView.controlsStyle = .none
        playerView.showsSharingServiceButton = false
        playerView.showsFrameSteppingButtons = false
        playerView.showsFullScreenToggleButton = false
        return playerView
    }
    
    func updateNSView(_ nsView: AVPlayerView, context: Context) {
        nsView.player = player
    }
}
```

#### PlaybackControlsView.swift (Lines 1-56)

```swift
import SwiftUI

struct PlaybackControlsView: View {
    @ObservedObject var session: VideoSessionManager
    
    @State private var sliderValue: Double = 0
    @State private var isDragging = Bool
    
    var body: some View {
        VStack(spacing: 8) {
            // Timeline slider
            Slider(
                value: $sliderValue,
                in: 0...(session.duration > 0 ? session.duration : 1),
                onEditingChanged: { editing in
                    isDragging = editing
                    session.isScrubbing = editing
                    
                    if editing {
                        sliderValue = session.currentTime
                    } else {
                        session.seek(to: sliderValue)
                    }
                }
            )
            
            // Time display and play/pause button
            HStack {
                Button {
                    session.togglePlayPause()
                } label: {
                    Image(systemName: session.isPlaying ? "pause.fill" : "play.fill")
                }
                
                Text("\(format(isDragging ? sliderValue : session.currentTime)) / \(format(session.duration))")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                
                Spacer()
            }
        }
        .padding()
        
        // Sync slider when player updates time
        .onChange(of: session.currentTime) { _, newValue in
            if !isDragging {
                sliderValue = newValue
            }
        }
        .onAppear {
            sliderValue = session.currentTime
        }
    }
    
    private func format(_ seconds: Double) -> String {
        guard seconds.isFinite else { return "--:--" }
        let total = Int(seconds)
        return String(format: "%02d:%02d", total / 60, total % 60)
    }
}
```

#### EmptyPlayerView.swift (Lines 1-51)

```swift
import SwiftUI
import UniformTypeIdentifiers

struct EmptyPlayerView: View {
    @ObservedObject var session: VideoSessionManager
    @State private var isImporterPresented = Bool
    
    var body: some View {
        VStack {
            Spacer()
            
            // Icon and description
            Image(systemName: "video")
                .font(.system(size: 50))
                .foregroundStyle(.secondary)
            
            Text("No Video Loaded")
                .font(.title2)
                .padding(.top, 8)
            
            Text("Open a video file to inspect its details.")
                .foregroundStyle(.secondary)
                .padding(.top, 2)
            
            // Open button
            Button("Open Video") {
                isImporterPresented = true
            }
            .padding(.top, 16)
            
            Spacer()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(.background)
        
        // File picker modifier
        .fileImporter(
            isPresented: $isImporterPresented,
            allowedContentTypes: [.movie]
        ) { result in
            switch result {
            case .success(let url):
                session.loadVideo(from: url)
                print("Selected file:", url)
                
            case .failure(let error):
                session.errorMessage = error.localizedDescription
                print("Failed to import file:", error.localizedDescription)
            }
        }
    }
}
```

#### ThumbnailStripView.swift (Lines 1-37)

```swift
import SwiftUI

struct ThumbnailStripView: View {
    let thumbnails: [ThumbnailItem]
    
    var body: some View {
        ScrollView(.horizontal, showsIndicators: true) {
            HStack(alignment: .top, spacing: 12) {
                ForEach(thumbnails) { thumbnail in
                    VStack(spacing: 6) {
                        // Thumbnail image
                        Image(nsImage: thumbnail.image)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 140, height: 80)
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                        
                        // Time label
                        Text(thumbnail.timeText)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
            .padding()
        }
    }
}
```

#### InspectorPlaceholderView.swift (Lines 1-67)

```swift
import SwiftUI
import AVFoundation

struct InspectorPlaceholderView: View {
    @ObservedObject var session: VideoSessionManager
    
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                // Header
                Text("Inspector")
                    .font(.title2)
                    .bold()
                
                // File information section
                Text("File Name: \(session.fileInfo?.fileName ?? "—")")
                Text("Asset Loaded: \(session.asset == nil ? "No" : "Yes")")
                Text("Duration: \(session.fileInfo?.durationText ?? "—")")
                Text("Resolution: \(session.fileInfo?.resolutionText ?? "—")")
                Text("Codec: \(session.fileInfo?.codecText ?? "—")")
                Text("FPS: \(session.fileInfo?.fpsText ?? "—")")
                
                Divider().padding(.vertical, 4)
                
                // Tracks section
                Text("Tracks")
                    .font(.headline)
                
                if session.tracks.isEmpty {
                    Text("No tracks loaded")
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(session.tracks) { track in
                        VStack(alignment: .leading, spacing: 4) {
                            Text(track.type)
                                .font(.subheadline)
                                .bold()
                            
                            Text(track.description)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        .padding(.bottom, 6)
                    }
                }
                
                // Error display
                if let errorMessage = session.errorMessage {
                    Divider().padding(.vertical, 4)
                    
                    Text("Error")
                        .font(.headline)
                    
                    Text(errorMessage)
                        .foregroundStyle(.red)
                }
                
                Spacer()
            }
            .padding()
        }
        .frame(width: 280, alignment: .topLeading)
        .background(.regularMaterial)
    }
}
```

---

## Data Models - Complete Structure

### ThumbnailItem.swift (Lines 1-15)

```swift
import Foundation
import AppKit

struct ThumbnailItem: Identifiable {
    let id: UUID = UUID()           // Unique identifier for SwiftUI ForEach
    let timeText: String            // Formatted timestamp "MM:SS"
    let image: NSImage              // Extracted video frame
}
```

### TrackInfo.swift (Lines 1-14)

```swift
import Foundation

struct TrackInfo: Identifiable {
    let id = UUID()                 // Unique identifier for SwiftUI ForEach
    let type: String                // "Video", "Audio", "Subtitle", or "Text"
    let description: String         // Detailed track information
}
```

### VideoFileInfo.swift (Lines 1-16)

```swift
import Foundation

struct VideoFileInfo {
    let fileName: String            // Original video file name
    let durationText: String        // Formatted duration "MM:SS"
    let resolutionText: String      // Resolution "WxH"
    let fpsText: String             // Frame rate (e.g., "30.00 fps")
    let codecText: String           // Codec identifier (e.g., "H.264", "HEVC")
}
```

---

## Summary of Key Technical Decisions

| Decision | Rationale |
|----------|-----------|
| `@MainActor` on VideoSessionManager | Ensures all UI updates happen on main thread |
| `final class` for state manager | Prevents subclassing, maintains single source of truth |
| Security-scoped resources | Allows access to files outside app sandbox (e.g., Downloads) |
| 0.5s time observer interval | Balance between accuracy and CPU usage |
| Fixed 6 thumbnails | Memory/performance optimization while maintaining usability |
| Async/await for data loading | Modern Swift concurrency, cleaner than completion handlers |
| NSViewRepresentable bridge | Leverages existing AppKit AVPlayerView with SwiftUI UI |

---

## Performance Characteristics

| Operation | Complexity | Notes |
|-----------|------------|-------|
| Video load | O(n) where n = video duration | Thumbnail generation is linear in time |
| Metadata extraction | O(1) | Single pass through track metadata |
| Track loading | O(m) where m = number of tracks | Typically 2-5 tracks per video |
| UI updates | O(1) per property change | SwiftUI's diffing algorithm |

---

## Memory Considerations

- **Thumbnails**: Each thumbnail is an NSImage (potentially large). Fixed at 6 to control memory usage.
- **AVAsset**: Holds reference to the entire video file, keeps it in memory during playback.
- **Player buffer**: AVPlayer maintains a playback buffer based on network conditions and available memory.

---

## Error Handling Strategy

1. **Try-catch blocks** around all async operations
2. **errorMessage property** stores last error for UI display
3. **Graceful degradation** - app continues even if some data fails to load
4. **User feedback** through inspector panel error section