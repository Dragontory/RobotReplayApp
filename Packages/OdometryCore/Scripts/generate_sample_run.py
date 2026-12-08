#!/usr/bin/env python3
"""Generate the deterministic bundled run for Odometry Replay.

The reference pose integrates ideal differential-drive wheel travel.
The estimated pose integrates the same commands after a constant wheel-measurement
scale, which is what a biased encoder would report.

World frame: +x right, +y up, yaw 0 along +x, positive yaw counterclockwise.
Units: meters, seconds, radians.
"""

from __future__ import annotations

import math
from pathlib import Path

TRACK_WIDTH_M = 0.35
LEFT_MEASUREMENT_SCALE = 1.02
RIGHT_MEASUREMENT_SCALE = 0.99
DT_S = 0.05

# In-place left turn of exactly 90 degrees over 1.40 s (28 steps of 0.05 s).
TURN_DURATION_S = 1.40
TURN_OMEGA = (math.pi / 2) / TURN_DURATION_S
TURN_RIGHT_MPS = TURN_OMEGA * TRACK_WIDTH_M / 2
TURN_LEFT_MPS = -TURN_RIGHT_MPS

# duration_s, true left wheel m/s, true right wheel m/s, name
SEGMENTS = [
    (6.00, 0.40, 0.40, "straight"),
    (TURN_DURATION_S, TURN_LEFT_MPS, TURN_RIGHT_MPS, "left_pivot"),
    (4.00, 0.40, 0.40, "straight"),
    (TURN_DURATION_S, TURN_LEFT_MPS, TURN_RIGHT_MPS, "left_pivot"),
    (5.00, 0.35, 0.35, "straight"),
    (2.00, 0.45, 0.20, "right_arc"),
    (3.00, 0.40, 0.40, "straight"),
]

HEADER = (
    "time_s,estimated_x_m,estimated_y_m,estimated_yaw_rad,"
    "reference_x_m,reference_y_m,reference_yaw_rad"
)

OUT = (
    Path(__file__).resolve().parents[1]
    / "Sources"
    / "OdometryCore"
    / "Resources"
    / "sample_run.csv"
)


def wrap(radians: float) -> float:
    """Match Angle.wrap: truncating remainder into (-pi, pi]."""
    two_pi = 2 * math.pi
    wrapped = math.fmod(radians, two_pi)
    if wrapped <= -math.pi:
        wrapped += two_pi
    elif wrapped > math.pi:
        wrapped -= two_pi
    return wrapped


def signed_delta(start: float, end: float) -> float:
    return wrap(end - start)


def step_pose(pose: tuple[float, float, float], left: float, right: float, dt: float):
    x, y, yaw = pose
    dtheta = (right - left) / TRACK_WIDTH_M * dt
    distance = (right + left) / 2 * dt
    mid_yaw = yaw + dtheta / 2
    x += distance * math.cos(mid_yaw)
    y += distance * math.sin(mid_yaw)
    yaw = wrap(yaw + dtheta)
    return (x, y, yaw)


def generate() -> list[tuple[float, tuple[float, float, float], tuple[float, float, float]]]:
    reference = (0.0, 0.0, 0.0)
    estimated = (0.0, 0.0, 0.0)
    rows = [(0.0, estimated, reference)]
    step_index = 0
    for duration, left, right, _name in SEGMENTS:
        elapsed = 0.0
        while elapsed < duration - 1e-12:
            dt = min(DT_S, duration - elapsed)
            estimated = step_pose(
                estimated,
                left * LEFT_MEASUREMENT_SCALE,
                right * RIGHT_MEASUREMENT_SCALE,
                dt,
            )
            reference = step_pose(reference, left, right, dt)
            elapsed += dt
            step_index += 1
            rows.append((round(step_index * DT_S, 6), estimated, reference))
    return rows


def format_row(time_s: float, estimated, reference) -> str:
    values = [
        f"{time_s:.6f}",
        f"{estimated[0]:.10f}",
        f"{estimated[1]:.10f}",
        f"{estimated[2]:.10f}",
        f"{reference[0]:.10f}",
        f"{reference[1]:.10f}",
        f"{reference[2]:.10f}",
    ]
    return ",".join(values)


def pose_error(estimated, reference) -> tuple[float, float]:
    dx = estimated[0] - reference[0]
    dy = estimated[1] - reference[1]
    position = math.hypot(dx, dy)
    heading = signed_delta(reference[2], estimated[2])
    return position, heading


def check_wrap_convention() -> None:
    almost_opposite = signed_delta(math.radians(-179), math.radians(179))
    degrees = math.degrees(almost_opposite)
    if abs(degrees - (-2.0)) > 1e-9:
        raise SystemExit(f"heading wrap check failed: {degrees}")
    reverse = math.degrees(signed_delta(math.radians(179), math.radians(-179)))
    if abs(reverse - 2.0) > 1e-9:
        raise SystemExit(f"reverse heading wrap check failed: {reverse}")


def main() -> None:
    check_wrap_convention()
    rows = generate()
    lines = [HEADER]
    previous_time = None
    for time_s, estimated, reference in rows:
        if previous_time is not None and time_s <= previous_time:
            raise SystemExit(f"timestamp did not increase at {time_s}")
        previous_time = time_s
        lines.append(format_row(time_s, estimated, reference))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_text("\n".join(lines) + "\n", encoding="utf-8")

    # Re-read the rounded file so printed errors match what the parser will see.
    parsed = []
    for line in OUT.read_text(encoding="utf-8").splitlines()[1:]:
        if not line.strip():
            continue
        parts = [float(item) for item in line.split(",")]
        parsed.append(parts)

    def at(time_s: float):
        for parts in parsed:
            if abs(parts[0] - time_s) < 1e-9:
                estimated = (parts[1], parts[2], parts[3])
                reference = (parts[4], parts[5], parts[6])
                return estimated, reference, pose_error(estimated, reference)
        raise SystemExit(f"missing sample at {time_s}")

    estimated, reference, error = at(6.7)
    end_estimated, end_reference, end_error = at(parsed[-1][0])
    print(f"wrote {OUT}")
    print(f"samples {len(parsed)}")
    print(f"end_s {parsed[-1][0]:.6f}")
    print(f"turn_left_mps {TURN_LEFT_MPS:.8f}")
    print(f"turn_right_mps {TURN_RIGHT_MPS:.8f}")
    print(f"t6.7_estimated {estimated[0]:.9f} {estimated[1]:.9f} {estimated[2]:.9f} {math.degrees(estimated[2]):.9f}")
    print(f"t6.7_reference {reference[0]:.9f} {reference[1]:.9f} {reference[2]:.9f} {math.degrees(reference[2]):.9f}")
    print(f"t6.7_position_error_m {error[0]:.9f}")
    print(f"t6.7_heading_error_rad {error[1]:.9f}")
    print(f"t6.7_heading_error_deg {math.degrees(error[1]):.9f}")
    print(f"end_position_error_m {end_error[0]:.9f}")
    print(f"end_heading_error_deg {math.degrees(end_error[1]):.9f}")
    print(f"end_reference {end_reference[0]:.6f} {end_reference[1]:.6f} {math.degrees(end_reference[2]):.3f}")
    print(f"end_estimated {end_estimated[0]:.6f} {end_estimated[1]:.6f} {math.degrees(end_estimated[2]):.3f}")

    t = 0.0
    for duration, left, right, name in SEGMENTS:
        print(f"segment {t:.2f} {t + duration:.2f} {name} vl={left:.8f} vr={right:.8f}")
        t += duration


if __name__ == "__main__":
    main()
