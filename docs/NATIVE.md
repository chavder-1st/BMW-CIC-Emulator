# CIC High host

The target is the CIC High board with an SH7785 processor. The guest runs its own SH-4 instructions. A [BMW HMI developer's project history](https://mgsoftware.de/profil/hmi-entwicklung-bmw-ag) lists QNX and GNU C++ among the technologies used for head unit development. The language of every firmware component is unknown.

The [offline lab](LAB.md) uses the same [AppKit window](../src/CIC/Window.mm) with a direct child process. The diagram below describes the standard host.

## Runtime boundaries

```mermaid
flowchart LR
    W[AppKit window] -->|controller events| C[C++ client]
    C -->|loopback HTTP| I[External IDEmu service]
    I --> Q[QEMU CIC machine]
    Q --> G[SH-4 guest]
    G -->|guest framebuffer| I
    I -->|1280 × 480 RGB| W
```

- [Client.cpp](../src/CIC/Client.cpp) checks the selected guest, handles controller sequences and validates raw frames. [Json.mm](../src/CIC/Json.mm) decodes IDEmu metadata with Foundation. [Loopback.cpp](../src/CIC/Loopback.cpp) uses system libcurl on IPv4 loopback only. No redirects, proxies, credentials, phone links or internet requests are needed.
- [Desktop.mm](../src/CIC/Desktop.mm) presents one guest at a time. The window starts offline. Frame polling and ordered controls have separate queues. There is one outstanding frame request and at most twelve pending input events. Disconnect discards stale updates.
- The [IDEmu service](https://github.com/herrbimmer/IDEmu/blob/v0.2.0/docs/API.md) supplies the runtime. The host offers only ready CIC environments and requests a start only after explicit selection. It checks the current runtime before input, again before button release and after a frame arrives. The service addresses inputs globally. Avoid switching guests in IDEmu while connected because the check and input are separate requests.
- Frames must carry a valid sequence, RGB format and exactly 1,843,200 bytes. HTTP 204 keeps the previous frame. Input and display are cleared on disconnect or an invalid runtime. No vehicle information is persisted.

## Local service lifecycle

[Service.mm](../src/CIC/Service.mm) starts a separate IDEmu process only after a connection refusal and explicit user interaction. It looks for the local runtime described in the README, uses Homebrew Python 3.13 when present and falls back to the system Python 3. A private `lib` directory in that runtime, when present, is added to the child process library search path. Nothing is downloaded by the app. A Python installation that strips dynamic loader variables needs dependencies available at their expected system paths.

The launcher retries catalog reads during startup. Errors from a pre-existing listener never trigger a replacement process. The host can query the CIC package inventory when no guest is ready. It displays missing package IDs and the version, without saving local paths. The IDEmu setup button opens the loopback interface in the default browser. Quitting terminates only the service started by this host.

## Guest requirements

The [IDEmu v0.2.0 CIC builder](https://github.com/herrbimmer/IDEmu/blob/v0.2.0/idemu/cic.py) identifies packages `000003a6` and `00000417` at version `008_090_002`. Its [board model](https://github.com/herrbimmer/IDEmu/blob/v0.2.0/src/cic/cic.c) is a custom QEMU machine. A stock QEMU build may lack `-M cic`. The client does not import raw flash dumps or convert BMW software packages. Package compatibility must be verified separately for each firmware revision.

## Evidence and limits

The default checks use a synthetic [loopback peer](../tests/CIC/fixture.py). They cover ready and inactive guests, refused starts, a guest change during a key press, display shape, malformed replies, transport limits and input mapping. The optional [CPU test](../tools/cic-smoke.cpp) starts the external CIC board paused, loads 24 bytes of original test code, checks zeroed RAM, and runs an SH-4 loop that adds the integers from 100 down to 1. The expected memory value is 5050. The private monitor uses standard I/O. The test stops the process after ten seconds at most under normal scheduling.

The CPU test exercises instruction execution and memory. It does not boot QNX or HmiMain. A synthetic frame proves no OEM menu, map, audio, HUD, CAN or CarPlay behavior. No in-vehicle testing or firmware installation is part of this project.
