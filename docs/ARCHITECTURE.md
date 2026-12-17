# Host architecture

The desktop executable owns a single session on the main thread. A 100 ms timer advances simulation time by one step per delivery. A slow host or modal dialog may delay delivery. The model never reads a vehicle clock. UI input dispatches immediately.

```mermaid
flowchart LR
    UI[AppKit keyboard, pointer, dial] --> S[Studio]
    T[Virtual clock] --> S
    S --> V[Vehicle model]
    S --> P[Extension registry]
    F[Local JSON] --> B[Validation]
    G[Explicit GitHub import] --> B
    B --> P
    P <--> E[Local extension store]
    V --> R[Formatted values]
    R --> P
    P --> D[Display and inspector]
    S --> D
    D --> PNG[PNG export]
```

## Boundaries

- [Desktop](../src/Desktop) handles the macOS window, menu, focus, import dialogs, file selection and review mode. The display is the default view. Developer controls are opt-in.
- [Interface](../src/Interface) draws the display, controller, parking guides, panels and startup artwork. Hit testing uses the inverse of the drawing transform. Display-only export targets 1280 × 480 or 800 × 480. The small profile tests layout scaling.
- [Session](../src/Session) owns the navigation stack, options, clock, interruption priority, source state, language and settings. German host strings live in [the catalog](../assets/Localization/de.json). English keys provide the fallback. Some domain labels and system dialogs have their own localization.
- [Simulation](../src/Simulation) generates values in canonical units. Only valid values reach formatters. Conversions never change the underlying sensor. See [signal semantics](VEHICLE_DATA.md).
- [Applications](../src/Applications) validates the versioned extension contract and manages sessions. There is no guest code execution. A separately triggered, bounded GitHub request can supply the same JSON accepted from disk.

## Fault boundaries and recovery

Standby covers parking states. The camera covers parking distance control. Each dismissal removes one layer. Active extensions resume once all layers are gone. Malformed imports preserve the existing registry. Simulating a fault closes the active session and returns to the main menu. No restart loop runs.

Settings and installed manifests are separate under `~/Library/Application Support/Chavder CIC/`. Settings version 1 is size-limited. Invalid preferences fall back to defaults. Rejected extension files are skipped at startup. Quit the app and move the affected file aside to diagnose a recurring error. Moving the entire folder aside starts a clean session without discarding the old files.

Version 1 of the JSON format is a host interface. Future platforms can use fixed examples as contract tests. Any native adapter will need an independent ABI, platform and licensing review.
