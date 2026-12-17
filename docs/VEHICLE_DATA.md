# Synthetic vehicle data

Chavder CIC generates all readings on the Mac. The simulation requires no network or connected hardware. Its profiles, ranges and timing serve display and error-handling tests. They provide no information about operating limits or the signals available on an actual car.

## Try a repeatable test

Press **Tab** to open the developer panel, select **Sensors** and choose the **F30** profile. The main menu has no live sensor page. You can perform these checks without installing an extension.

1. Choose **Missing sensor** in the top selector. Engine oil should read **Missing**. Click its eye icon to show it again.
2. Choose **Stale data**. The oil row should now read **Stale**. Drag its bar to supply a fresh manual reading. Click the reset arrow to return to the stale sample.
3. Choose **Reconnect**. All sensor rows start offline. Press **Space** before three seconds elapse to hold that state. Resume and watch them recover at three seconds of simulation time.
4. Switch to **Basic**. Gearbox oil, rail pressure, intake temperature and torque become unavailable. Return to **F30** to restore them.

To see the same changes in an extension, [install](PLUGINS.md) the optional [Signal Grid](../examples/grid.json) from the source repository and open it under **Vehicle info**. The app download includes no examples. A dash in the grid means the reading is unavailable. A numeric zero is a valid sample.

## Editing signals

Scroll over **Sensors** or use **More sensors** to switch between two pages. Dragging a bar reveals the signal and pins its value. The eye hides or reveals it without clearing a manual value. The reset arrow clears the override. A disconnected data link or an unsupported profile still prevents a reading.

The **Data** switch simulates a connection loss. **Phone** changes the simulated pairing state independently. **Camera** and **PDC** (parking distance control) display synthetic overlays. **Ignition** and **Engine** control the simulated power state. See the [simulator guide](SIMULATOR.md) for overlay priority and shortcuts.

## Signal keys

Use these case-sensitive keys as [extension sources](PLUGINS.md). The bounds constrain manual input. Decimal places describe formatting. The imperial setting converts speed to mph and temperatures to °F for display. Internal values keep the units below.

| Key | Quantity | Unit | Inclusive bounds | Decimals | Basic |
| --- | --- | --- | --- | --- | --- |
| `speed` | Speed magnitude | km/h | 0 to 300 | 0 | Yes |
| `rpm` | Engine speed | rpm | 0 to 8000 | 0 | Yes |
| `boost` | Boost relative to atmosphere | bar | −0.5 to 3 | 2 | Yes |
| `oil` | Engine oil temperature | °C | −40 to 180 | 0 | Yes |
| `coolant` | Coolant temperature | °C | −40 to 150 | 0 | Yes |
| `transmission` | Gearbox oil temperature | °C | −40 to 180 | 0 | No |
| `battery` | Supply voltage | V | 8 to 16 | 1 | Yes |
| `rail` | Fuel rail pressure | bar | 0 to 2500 | 0 | No |
| `intake` | Intake air temperature | °C | −40 to 140 | 0 | No |
| `torque` | Torque | Nm | −150 to 800 | 0 | No |
| `ambient` | Absolute atmospheric pressure | bar | 0.6 to 1.1 | 2 | Yes |

The F30 fixture exposes all eleven keys. Basic is deliberately incomplete. Both are test profiles. The host can read `absoluteBoost` as `ambient + boost` in bar. If either input is unavailable, the result is unavailable. This derived value has no separate manifest key.

## Scenarios

Use the first column with `--scenario` when launching [from Terminal](SIMULATOR.md#repeat-from-terminal). Selecting a scenario restarts its clock, clears manual changes to readings and resets the data link and parking states. The profile and phone state persist across scenario changes.

| Scenario key | Initial state or waveform |
| --- | --- |
| `winter`, `summer` | Stationary cold starts at −8 °C and 28 °C. Elevated idle decays with time. |
| `warmup` | City motion with all three fluids starting at 39 °C and warming at different rates. |
| `city` | Stop-and-go cycle with varying engine speed and load. |
| `highway` | Speeds varying around 126 km/h. |
| `sprint` | Repeated 22-second cycle, 10 seconds accelerating and 12 slowing down. |
| `idle`, `warm` | Stationary engine with warm fluids. Warm start includes a brief rise in engine speed. |
| `off` | Engine stopped, ignition on. Zero rpm is valid. |
| `missing` | Oil hidden until enabled again. |
| `stale` | The oil sample is already three seconds old and receives no updates. |
| `dropout` | Data link offline until restored manually or another scenario starts. |
| `reconnect` | Data link recovers once as virtual time reaches three seconds. |
| `reverse`, `pdc` | Rear camera state with slow reverse motion, or parking sensors at rest. |

Motion and temperature curves are illustrative and accelerated. They use virtual time without randomness. They model neither ignition hardware nor a powertrain. Manual changes are independent, so intentionally inconsistent inputs are possible.

## Swift host API

Keep calls to [Vehicle](../src/Simulation/Vehicle.swift) on the UI thread. The host controls time through `tick(_:)` in seconds. Each positive step rounds the resulting clock to microsecond precision. Pausing freezes the clock. Standby also suppresses readings. Turning the ignition off stops the engine and clears parking states. Starting the engine restores ignition. The phone state is independent of the simulated data link.

```swift
let vehicle = Vehicle()
vehicle.start(.reconnect)
precondition(vehicle.value(.speed) == nil)
vehicle.tick(3)
vehicle.set(.speed, 0)
precondition(vehicle.value(.speed) == 0)
vehicle.hide(.speed, true)
precondition(vehicle.status(.speed) == "missing")
vehicle.hide(.speed, false)
vehicle.set(.speed, nil)
precondition(!vehicle.overridden(.speed))
```

- `start(_:)` clears manual values and hidden flags, resets the clock and activates the chosen scenario. It preserves the profile and phone state.
- `set(_:_:)` pins a signal until cleared with `nil`. Hiding a signal preserves its override. A manual value counts as fresh even in the stale fixture. It cannot restore a disconnected or unsupported source.
- `age(_:)` reports virtual seconds since sampling, or `nil` for offline and missing readings. Ordinary signals and overrides have age zero. An age above two seconds is stale. This threshold belongs to the test fixture.
- `status(_:)` returns `offline`, `missing`, `stale`, `invalid` or `valid` in order of precedence. Nonfinite and out-of-range overrides are invalid. Only valid samples yield a number from `value(_:)`. Render all other samples as unavailable.

[Vehicle tests](../tests/VehicleTests.swift) check replay with different step sizes, all sensor bounds, invalid overrides, pause and standby, thermal continuity, the two profiles and recovery after signal loss.
