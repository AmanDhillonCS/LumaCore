# LumaCore - Interactive Video Exploration Tool

## Vision Statement

**LumaCore is an interactive video exploration tool designed for technical workflows, learning, debugging, and content review.** Instead of passively watching videos, users load a video and gain precise control over playback with deep analytical capabilities. The app transforms video from something you watch into something you **explore and reason about**.

---

## Core Philosophy

| Traditional Player | LumaCore (This App) |
|-------------------|---------------------|
| Play/pause only | Precise frame-level control |
| Basic timeline scrubbing | Smooth, jitter-free scrubbing |
| Metadata in sidebar | Deep analysis panel with real-time data |
| Passive consumption | Active exploration |
| "What happened?" | "When and why did it happen?" |

---

## Target Use Cases

### 1. **Technical Workflows**
- Review recorded sessions (debugging, code reviews)
- Analyze performance metrics synced to video timeline
- Correlate visual events with logs/data streams

### 2. **Learning & Education**
- Break down complex tutorials frame-by-frame
- Sync notes to specific timestamps
- Create searchable annotations per scene

### 3. **Content Creation**
- Review footage for editing decisions
- Identify exact moments for cuts/transitions
- Analyze timing of visual elements

### 4. **Debugging & QA**
- Replay bug scenarios with precise control
- Sync error logs to video timeline
- Compare expected vs actual behavior frame-by-frame

---

## Feature Roadmap

### ✅ Phase 1: Foundation (COMPLETE)
- [x] AVPlayer integration via NSViewRepresentable
- [x] VideoSessionManager state management
- [x] Play/pause/seek functionality
- [x] Periodic time observer for playback tracking
- [x] Smooth slider with 2-state pattern (no jitter)
- [x] Basic metadata display (file info, codec, resolution)

### 🎯 Phase 2: Enhanced Controls (CURRENT)
- [ ] 10-second forward/back buttons
- [ ] Better time formatting and display
- [ ] Disabled state styling for empty player
- [ ] Keyboard shortcuts (space=play/pause, arrows=seek)

### 🔍 Phase 3: Deep Analysis Panel
- [ ] Real-time performance metrics (FPS, dropped frames)
- [ ] Buffer health visualization
- [ ] Decode time tracking per codec
- [ ] Track-level details (audio channels, language, bitrate)

### 📊 Phase 4: Timeline Annotations
- [ ] Add timestamps with labels/descriptions
- [ ] Color-code annotations by type
- [ ] Search/filter annotations
- [ ] Export annotations as JSON/CSV

### 📈 Phase 5: Data Visualization Layer
- [ ] Graph panel showing metrics over time
- [ ] Sync graphs to video timeline
- [ ] Zoom/pan timeline for deep inspection
- [ ] Overlay multiple data streams (CPU, memory, FPS)

### 🤖 Phase 6: AI-Powered Insights (Future)
- [ ] Automatic scene detection
- [ ] Object recognition with timestamps
- [ ] Speech-to-text transcription synced to video
- [ ] Smart search across all annotations + transcripts

---

## Architecture Overview

```mermaid
graph TB
    subgraph "User Interface Layer"
        A[ContentView] --> B[VideoPlayerContainerView]
        A --> C[PlaybackControlsView]
        A --> D[ThumbnailStripView]
        A --> E[InspectorPanel]
        A --> F[AnalysisPanel]
        A --> G[AnnotationPanel]
    end
    
    subgraph "State Management"
        H[VideoSessionManager<br/>@ObservableObject]
    end
    
    subgraph "Data Models"
        I[VideoFileInfo]
        J[TrackInfo]
        K[PerformanceMetrics]
        L[Annotation]
        M[GraphDataPoint]
    end
    
    subgraph "External Data Sources"
        N[AVFoundation APIs]
        O[User Annotations]
        P[Analytics Engine]
    end
    
    B --> H
    C --> H
    D -.-> K
    E --> H
    F --> H & I & J & K & L
    G --> H & L
    
    H --> N
    H --> O
    H --> P
```

---

## Key Technical Patterns

### 1. **Two-State Slider Pattern** (Already Implemented)
- `currentTime` = source of truth from AVPlayer
- `sliderValue` = local UI state for dragging
- Prevents jitter by separating user input from player updates

### 2. **Observer Pattern**
- All views observe VideoSessionManager via @ObservedObject
- State changes propagate automatically to all dependent views
- Enables real-time sync between video and analysis panels

### 3. **Async/Metadata Pipeline**
```mermaid
flowchart LR
    A[Video Loaded] --> B[Extract Metadata]
    B --> C[Load Tracks]
    C --> D[Generate Thumbnails]
    D --> E[Start Performance Monitoring]
    E --> F[UI Ready for Exploration]
```

### 4. **Timeline Synchronization**
- All data sources (logs, graphs, annotations) use the same time reference
- Seek operations update all synchronized views simultaneously
- Enables precise correlation between visual events and other data

---

## Data Flow Example: User Seeks to Frame X

```mermaid
sequenceDiagram
    participant User
    participant Slider as PlaybackControlsView
    participant Session as VideoSessionManager
    participant Player as AVPlayer
    participant Analysis as AnalysisPanel
    
    User->>Slider: Drag slider to position X
    Slider->>Session: isScrubbing = true
    Slider->>Session: seek(to: X)
    
    Note over Session,Player: Pause time observer updates
    Session->>Player: player.seek(to: X)
    
    Player-->>Session: Seek complete
    Session->>Session: currentTime = X
    
    Note over Session,Analysis: Notify all observers
    Session-->>Slider: isScrubbing = false
    Session-->>Analysis: Update all panels to time X
    Analysis-->>User: Show data at frame X
```

---

## Future Expansion Points

### Plugin Architecture (Long-term)
- Allow third-party analysis modules
- Each module provides its own panel and metrics
- Standard API for video sync and annotation

### Cloud Integration
- Upload videos with annotations
- Share projects with team members
- Collaborative review sessions

### Export Formats
- JSON export of all annotations + metadata
- CSV export of performance metrics over time
- PDF report generation for presentations

---

## Success Metrics

| Metric | Target |
|--------|--------|
| Slider smoothness | No visible jitter during drag |
| Seek accuracy | Frame-level precision |
| Panel sync latency | < 50ms from seek to all panels update |
| Memory usage | Stable under 2GB for typical videos |
| Startup time | < 3 seconds to load and display video |

---

## Summary

**LumaCore is not just a player—it's an exploration tool.** Every feature serves the goal of giving users deep, precise control over video content while providing analytical depth that turns passive watching into active investigation. The foundation is solid; now we build out the panels, metrics, and tools that make this vision real.