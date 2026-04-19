# Essential Swift Syntax for Video Player Development

This document explains all the key Swift concepts and syntax patterns used in building your custom video player, explained line-by-line for learning purposes.

---

## Table of Contents
1. [Property Wrappers](#property-wrappers)
2. [ObservableObject & Published](#observableobject--published)
3. [@State vs @ObservedObject vs @StateObject](#state-vs-observedobject-vs-stateobject)
4. [Async/Await Pattern](#asyncawait-pattern)
5. [Closures and Completion Handlers](#closures-and-completion-handlers)
6. [Binding in SwiftUI](#binding-in-swiftui)
7. [Combine Publishers & Subscribers](#combine-publishers--subscribers)
8. [Extension Methods](#extension-methods)
9. [Optional Chaining & Nil Coalescing](#optional-chaining--nil-coalescing)
10. [Weak References in Closures](#weak-references-in-closures)

---

## 1. Property Wrappers

Property wrappers are a Swift feature that lets you add functionality to properties with special syntax.

### @Published - Automatic UI Updates

```swift
@Published var currentTime: Double = 0
@Published var isPlaying: Bool = false
@Published var duration: Double = 0
```

**What it does**: When a `@Published` property changes, all views observing this object automatically refresh.

**How it works internally**:
- SwiftUI creates a "publisher" for each published property
- Views subscribe to these publishers
- When value changes → publisher sends notification → views update

**Example**:
```swift
class VideoSessionManager: ObservableObject {
    @Published var currentTime: Double = 0
    
    func updateTime() {
        self.currentTime = 5.0  // All views see this change and update!
    }
}
```

### @State - Local View State

```swift
@State private var sliderValue: Double = 0
@State private var isDragging: Bool = false
```

**What it does**: Stores state that belongs to a specific view. Changes trigger the view to re-render.

**Key difference from @Published**:
- `@State` = local to ONE view
- `@Published` = shared across MULTIPLE views via ObservableObject

### @ObservedObject - Watch External State

```swift
@ObservedObject var session: VideoSessionManager
```

**What it does**: Tells SwiftUI "watch this object for changes"

**When to use**: When a view needs to observe an object created elsewhere (like in ContentView).

### @StateObject - Create & Own State

```swift
@StateObject private var session = VideoSessionManager()
```

**What it does**: Creates the object AND watches it. The object lives as long as the view exists.

**When to use**: In ContentView or root views where you create the state manager.

---

## 2. ObservableObject & Published

### Making a Class Observable

```swift
final class VideoSessionManager: ObservableObject {
    @Published var currentTime: Double = 0
}
```

**Breaking it down**:
- `class` = defines a reference type (objects are passed by reference)
- `ObservableObject` = protocol that makes the object observable to SwiftUI
- `@Published` = each property with this wrapper notifies observers when changed

### Why final class?

```swift
final class VideoSessionManager: ObservableObject {
    // ...
}
```

**Why `final`**: Prevents subclasses from overriding properties, ensuring predictable behavior.

---

## 3. @State vs @ObservedObject vs @StateObject

| Wrapper | Where Used | Purpose | Lifetime |
|---------|------------|---------|----------|
| `@State` | Inside View struct | Local view state | View lifecycle |
| `@Published` | In ObservableObject | Notify views of changes | Object lifecycle |
| `@ObservedObject` | In View | Watch external object | View lifecycle (object can outlive) |
| `@StateObject` | In View | Create & watch object | View lifecycle (object tied to view) |

### Example: All Three Together

```swift
// ContentView.swift - Creates and owns the session
struct ContentView: View {
    @StateObject private var session = VideoSessionManager()  // Owns it
    
    var body: some View {
        PlaybackControlsView(session: session)  // Passes to child views
    }
}

// PlaybackControlsView.swift - Observes the session
struct PlaybackControlsView: View {
    @ObservedObject var session: VideoSessionManager  // Watches it
    
    @State private var sliderValue: Double = 0  // Local state
    
    var body: some View {
        Slider(value: $sliderValue, ...)
    }
}
```

---

## 4. Async/Await Pattern

### Basic Async Function

```swift
private func loadMetadata(from asset: AVAsset, url: URL) async {
    // This function runs asynchronously (doesn't block UI thread)
}
```

**Key points**:
- `async` = this function can pause without blocking the caller
- Call with `await` to wait for completion
- Runs on background threads by default

### Calling Async Functions

```swift
Task {
    await loadMetadata(from: asset, url: url)
}
```

**Why use Task**: Wraps async code in a "task" that runs concurrently.

### Async/await with try/catch

```swift
do {
    let duration = try await asset.load(.duration)  // Can throw error
    let videoTracks = try await asset.loadTracks(withMediaType: .video)
} catch {
    errorMessage = "Failed to load metadata: \(error.localizedDescription)"
}
```

**Pattern**:
- `try` = function might fail
- `catch` = handles the failure
- `await` = waits for async operation

---

## 5. Closures and Completion Handlers

### Closure Syntax

```swift
{ [weak self] time in
    let seconds = CMTimeGetSeconds(time)
    DispatchQueue.main.async {
        guard let self else { return }
        self.currentTime = seconds
    }
}
```

**Breaking it down**:
- `{ ... }` = closure (anonymous function)
- `[weak self]` = weak reference to avoid memory leaks
- `time in` = parameter name after the opening brace
- `DispatchQueue.main.async` = run code on main thread later

### Completion Handler Pattern

```swift
func seek(to seconds: Double, completion: ((Bool) -> Void)? = nil) {
    player.seek(to: target, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] finished in
        DispatchQueue.main.async {
            self?.currentTime = seconds
            completion?(finished)  // Call the closure if provided
        }
    }
}
```

**Usage**:
```swift
session.seek(to: sliderValue) { _ in
    DispatchQueue.main.async {
        session.isScrubbing = false
    }
}
```

### Closure Parameter Shorthand

```swift
// Full syntax
player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { (time: CMTime) in
    // ...
}

// Shorthand - Swift infers parameter names from context
player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
    // ...
}

// Single parameter - can omit parentheses
player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { time in
    // ...
}

// No parameters - use underscore
someFunction { _ in
    // ...
}
```

---

## 6. Binding in SwiftUI

### What is a Binding?

A `Binding` is a two-way connection between UI and data:
- UI changes → updates data
- Data changes → updates UI

### Creating Bindings

```swift
// From @State or @Published
Slider(value: $sliderValue, ...)  // $ prefix creates binding

// Manual binding creation
Slider(
    value: Binding(
        get: { sliderValue },           // Read from this
        set: { newValue in             // Write to this
            sliderValue = newValue
        }
    ),
    in: 0...session.duration
)
```

### Binding Syntax Patterns

| Pattern | Use Case |
|---------|----------|
| `$variable` | Simple binding from @State/@Published |
| `Binding(get:set:)` | Custom two-way connection |
| `.bind(to:)` | Combine publisher to property |

---

## 7. Combine Publishers & Subscribers

### Publisher Pattern

```swift
statusCancellable = player.publisher(for: \.rate)
    .sink { [weak self] rate in
        DispatchQueue.main.async {
            self?.isPlaying = (rate != 0)
        }
    }
```

**Breaking it down**:
- `publisher(for: \.rate)` = creates a publisher that sends values when `.rate` changes
- `.sink { ... }` = subscribes to the publisher, runs closure on each value
- Returns a `Cancellable` (to unsubscribe later)

### onReceive Modifier

```swift
.onReceive(session.$currentTime) { newTime in
    if !isDragging {
        sliderValue = newTime
    }
}
```

**What it does**:
- `$currentTime` is the publisher for the `currentTime` property
- Runs closure each time `currentTime` changes
- Used to sync local state with published values

### Combining Publishers

```swift
// Multiple publishers
session.$currentTime
    .combineLatest(session.$duration) { currentTime, duration in
        // Called when either changes
    }
```

---

## 8. Extension Methods

### Adding Methods to Existing Types

```swift
extension AVPlayer {
    func play() {
        self.play()  // Calls original method
    }
    
    func pause() {
        self.pause()  // Calls original method
    }
}
```

**Why use extensions**:
- Add functionality without subclassing
- Organize code into logical groups
- Keep related methods together

### Computed Properties in Extensions

```swift
extension CMTime {
    var seconds: Double {
        return CMTimeGetSeconds(self)
    }
}
```

---

## 9. Optional Chaining & Nil Coalescing

### Optional Chaining (?.)

```swift
session.fileInfo?.fileName ?? "—"
session.fileInfo?.durationText ?? "—"
session.asset == nil ? "No" : "Yes"
```

**Breaking it down**:
- `?.` = if left side is not nil, access the property; otherwise returns nil
- `??` = if left side is nil, use right side as default value

### Common Patterns

```swift
// Safe unwrapping
if let player = session.player {
    // player is non-nil here
    player.play()
}

// One-liner with defaults
let fileName = fileInfo?.fileName ?? "Unknown"
let durationText = fileInfo?.durationText ?? "--:--"

// Ternary for boolean checks
Asset Loaded: \(session.asset == nil ? "No" : "Yes")
```

---

## 10. Weak References in Closures

### Memory Leak Prevention

```swift
player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
    guard let self else { return }
    // Use self here safely
}
```

**Why needed**:
- Closures capture variables by reference
- If closure holds strong reference to `self`, and `self` holds closure → memory leak
- `[weak self]` makes the reference weak (doesn't increase retain count)
- `guard let self else { return }` safely unwraps

### Strong vs Weak References

| Reference | When to Use |
|-----------|-------------|
| `[weak self]` | Closures that might outlive `self` |
| `[unowned self]` | Closures where `self` is guaranteed non-nil |
| No capture list | Short-lived closures, simple cases |

---

## Complete Example: Putting It All Together

### VideoSessionManager - Full Breakdown

```swift
@MainActor  // 1. All code runs on main thread (UI thread)
final class VideoSessionManager: ObservableObject {  // 2. Class that can be observed
    
    @Published var currentTime: Double = 0  // 3. Notifies views when changed
    @Published var duration: Double = 0
    @Published var isPlaying: Bool = false
    @Published var isScrubbing: Bool = false
    
    private var timeObserverToken: Any?  // 4. Store reference to remove later
    private var statusCancellable: AnyCancellable?  // 5. Combine subscription
    
    init() {
        addPeriodicTimeObserver()  // 6. Set up observer on initialization
    }
    
    deinit {  // 7. Cleanup when object is destroyed
        removePeriodicTimeObserver()
        statusCancellable?.cancel()
    }
    
    private func addPeriodicTimeObserver() {
        let interval = CMTime(seconds: 0.25, preferredTimescale: CMTimeScale(NSEC_PER_SEC))
        
        timeObserverToken = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            // 8. Weak reference to prevent memory leak
            guard let self else { return }  // 9. Safe unwrap
            
            if !self.isScrubbing {  // 10. Only update when not scrubbing
                self.currentTime = time.seconds.isFinite ? time.seconds : 0
                // 11. Ternary operator for conditional value
            }
        }
    }
    
    func seek(to seconds: Double, completion: ((Bool) -> Void)? = nil) {
        // 12. Optional closure parameter with default nil
        player.seek(to: target) { [weak self] finished in
            DispatchQueue.main.async {
                self?.currentTime = seconds  // 13. Optional chaining
                completion?(finished)  // 14. Call closure if provided
            }
        }
    }
}
```

---

## Quick Reference Cheat Sheet

| Syntax | Purpose | Example |
|--------|---------|---------|
| `@Published` | Auto-notify views of changes | `@Published var count: Int = 0` |
| `@State` | Local view state | `@State private var showMenu: Bool = false` |
| `@ObservedObject` | Watch external object | `@ObservedObject var viewModel: ViewModel` |
| `@StateObject` | Create & watch object | `@StateObject var session = Session()` |
| `async/await` | Async function calls | `let result = await fetchData()` |
| `$variable` | Create binding | `TextField("Name", text: $name)` |
| `?.` | Optional chaining | `object?.property ?? defaultValue` |
| `??` | Nil coalescing | `value ?? "default"` |
| `[weak self]` | Weak closure capture | `{ [weak self] in ... }` |
| `.sink { }` | Subscribe to publisher | `publisher.sink { value in ... }` |
| `.onReceive()` | SwiftUI subscriber | `.onReceive(publisher) { value in ... }` |

---

## Practice Exercises

Try these to reinforce your understanding:

1. **Create a counter**: Make an ObservableObject with @Published count, create a view that displays it and buttons to increment/decrement.

2. **Async data loading**: Create an async function that simulates fetching data, call it from a view using Task { await ... }.

3. **Binding practice**: Create a slider that updates a text field in real-time using $binding syntax.

4. **Weak reference fix**: Write a closure that captures self strongly and causes a memory leak, then fix it with [weak self].

---

## Summary

The key concepts for your video player:
1. **State management**: `@Published` + `ObservableObject` for shared state, `@State` for local UI state
2. **Async operations**: Use `async/await` and `Task` for non-blocking code
3. **Closures**: Essential for callbacks, completion handlers, and Combine subscriptions
4. **Bindings**: Two-way connection between UI and data using `$variable` or `Binding(get:set:)`
5. **Memory management**: `[weak self]` prevents memory leaks in closures

Master these patterns and you'll be comfortable with modern Swift/SwiftUI development!