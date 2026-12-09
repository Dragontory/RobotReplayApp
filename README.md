# Odometry Replay

Odometry Replay compares a differential-drive robot’s estimated trajectory with a simulated reference. The map, error chart, and numeric readouts are meant to follow one playback time, like reviewing a video.

The cross-platform math lives in the Swift package `Packages/OdometryCore`. It parses the trajectory CSV, looks up irregular timestamps, interpolates poses, and computes position and heading error. The iPad app imports that package. No ROS connection, account, or network is required.

## Run the core on Windows

Install Swift 5.9 or later from [swift.org](https://www.swift.org/install/). From the repository root in PowerShell:

```powershell
swift test --package-path .\Packages\OdometryCore
swift run --package-path .\Packages\OdometryCore OdometryDemo 6.7
```

`6.7` is a timestamp in seconds. Any time from `0` through `22.8` works. The same tool also accepts `--time 6.7`.

`OdometryDemo 6.7` prints:

```text
time_s: 6.700000
estimated_pose: x=2.393051 m, y=-0.247595 m, yaw=0.583611 rad (33.438440 deg)
reference_pose (simulated): x=2.400000 m, y=0.000000 m, yaw=0.785398 rad (45.000000 deg)
position_error_m: 0.247693
heading_error_rad: -0.201787
heading_error_deg: -11.561560
```

Swift may print a build-status line before that block. The pose lines are the tool’s own output.

## CSV schema

`Packages/OdometryCore/Sources/OdometryCore/Resources/sample_run.csv`

| Column | Unit | Meaning |
| --- | --- | --- |
| `time_s` | seconds | Sample time, strictly increasing |
| `estimated_x_m` | meters | Estimated position x |
| `estimated_y_m` | meters | Estimated position y |
| `estimated_yaw_rad` | radians | Estimated heading |
| `reference_x_m` | meters | Simulated reference position x |
| `reference_y_m` | meters | Simulated reference position y |
| `reference_yaw_rad` | radians | Simulated reference heading |

The parser accepts LF, CR, and CRLF line endings, a trailing blank line, a UTF-8 BOM, and any column order. It rejects a missing required column, a non-numeric or non-finite value, and a timestamp that does not increase. Those errors name the file row when the problem is on a particular line. Row 1 is the header.

## Coordinate convention and wheel bias

The world frame is a top-down map:

- +x points right
- +y points up
- yaw is radians, 0 along +x, positive counterclockwise

The reference is simulated, not a motion-capture log. Both poses start at (0, 0, 0). Each 0.05 s step integrates differential-drive wheel travel with the midpoint method and a track width of 0.35 m:

```text
dθ = (vr - vl) / 0.35 * dt
ds = (vr + vl) / 2 * dt
x += ds * cos(θ + dθ / 2)
y += ds * sin(θ + dθ / 2)
θ += dθ
```

The reference integrates the commanded wheel speeds. The estimate integrates those same speeds after a measurement bias: left-wheel travel is multiplied by 1.02 and right-wheel travel by 0.99. The left encoder reads 2% high and the right encoder reads 1% low.

The commanded motion is:

| Time (s) | Motion | True wheel speeds |
| --- | --- | --- |
| 0.00–6.00 | Straight | both 0.40 m/s |
| 6.00–7.40 | Left pivot, 90° | left −π/16 m/s, right +π/16 m/s |
| 7.40–11.40 | Straight | both 0.40 m/s |
| 11.40–12.80 | Left pivot, 90° | left −π/16 m/s, right +π/16 m/s |
| 12.80–17.80 | Straight | both 0.35 m/s |
| 17.80–19.80 | Right arc | left 0.45 m/s, right 0.20 m/s |
| 19.80–22.80 | Straight | both 0.40 m/s |

Regenerate the file with:

```powershell
py -3 .\Packages\OdometryCore\Scripts\generate_sample_run.py
```

## Walkthrough: first left turn

At **6.700000 s** the simulated robot is halfway through the first in-place left pivot. That sample is line 136 of `sample_run.csv`.

The reference is still at the corner where the opening straight ended, and its yaw is halfway through the 90° turn: x = 2.400000 m, y = 0.000000 m, yaw = 45.000000°. The estimate is at x = 2.393051 m, y = −0.247595 m, yaw = 33.438440°.

Position error is **0.247693 m**. Signed heading error (estimated yaw minus reference yaw, wrapped to the shortest angle) is **−11.561560°** (−0.201787 rad).

The straight section was commanded with equal wheel speeds, but the biased measurements make the estimate curve clockwise. At 6.000000 s, before the pivot starts, the estimate is already near y = −0.247 m with yaw −0.205714 rad, while the reference is at (2.4, 0) facing +x. The pivot then rotates the reference up to 45°. The estimate rotates too, but it started from that clockwise offset, so it only reaches 33.438440°.

By the last sample, 22.800000 s, the drift has grown to 1.557674 m and −36.833363°.

## Open the iPad app

On a Mac with Xcode 15 or later, open `OdometryReplay.xcodeproj` and select the scheme **OdometryReplay**. The target is iPadOS 17. Run it on an iPad simulator or a device.

The bundled demo loads on launch, paused at 0 s. Press Play, or drag the timeline slider. The map, the chart cursor, and the numeric readouts share that time. Playback follows the CSV timestamps, so irregular samples stay at the right speed. Speeds are 0.5×, 1×, and 2×. Scrubbing the slider or the chart pauses playback. Playback stops on the last sample. Restart returns to the first sample.

The map uses one fixed scale, with positive y up. The solid orange path is the estimate. The dashed blue path is the simulated reference. Faint strokes are the rest of the run, and the bright strokes are the path already traveled. The arrows are the estimated and reference poses at the selected instant.

The chart plots either position error in meters or signed heading error in degrees. Switch it with the Position / Heading control. The vertical line is the selected time.

To inspect the first left turn, scrub to **6.700 s**. Position error is 0.248 m and heading error is −11.56°.

**Import CSV** opens a file using the same columns as the demo. A bad file shows the row number and leaves the current run loaded. **Load Demo** returns to `sample_run.csv`.
