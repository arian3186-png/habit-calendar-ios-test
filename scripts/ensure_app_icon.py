#!/usr/bin/env python3
"""Generates a 1024x1024 opaque RGB AppIcon.png if missing or refreshes it for Xcode asset catalog."""
import math
import struct
import zlib
from pathlib import Path

SIZE = 1024


def clamp01(x: float) -> float:
    return 0.0 if x < 0.0 else (1.0 if x > 1.0 else x)


def mix(c1: tuple[int, int, int], c2: tuple[int, int, int], t: float) -> tuple[int, int, int]:
    t = clamp01(t)
    return (
        int(c1[0] + (c2[0] - c1[0]) * t + 0.5),
        int(c1[1] + (c2[1] - c1[1]) * t + 0.5),
        int(c1[2] + (c2[2] - c1[2]) * t + 0.5),
    )


def dist_segment(px: float, py: float, ax: float, ay: float, bx: float, by: float) -> float:
    vx, vy = bx - ax, by - ay
    wx, wy = px - ax, py - ay
    c1 = vx * wx + vy * wy
    if c1 <= 0.0:
        return math.hypot(px - ax, py - ay)
    c2 = vx * vx + vy * vy
    if c2 <= c1:
        return math.hypot(px - bx, py - by)
    t = c1 / c2
    return math.hypot(px - (ax + t * vx), py - (ay + t * vy))


def png_chunk(tag: bytes, data: bytes) -> bytes:
    return struct.pack("!I", len(data)) + tag + data + struct.pack("!I", zlib.crc32(tag + data) & 0xFFFFFFFF)


def render_icon_png() -> bytes:
    bg = (253, 243, 223)
    track = (245, 226, 189)
    amber = (227, 156, 41)
    sky = (237, 245, 255)
    blue = (64, 138, 242)

    cx = cy = SIZE / 2.0
    r_mid = 320.0
    r_half = 35.0
    start_ang = -math.pi / 2.0
    end_ang = start_ang + 2.0 * math.pi * 0.76
    cap1_x, cap1_y = cx + r_mid * math.cos(start_ang), cy + r_mid * math.sin(start_ang)
    cap2_x, cap2_y = cx + r_mid * math.cos(end_ang), cy + r_mid * math.sin(end_ang)

    raw = bytearray()
    for y in range(SIZE):
        raw.append(0)
        dy = y + 0.5 - cy
        for x in range(SIZE):
            dx = x + 0.5 - cx
            r = math.hypot(dx, dy)
            col = bg

            d_track = abs(r - r_mid) - r_half
            if d_track < 1.0:
                col = mix(col, track, 0.5 - d_track)

            ang = math.atan2(dy, dx)
            if ang < start_ang:
                ang += 2.0 * math.pi
            if start_ang <= ang <= end_ang:
                d_arc = abs(r - r_mid) - r_half
            else:
                d_arc = min(
                    math.hypot(x + 0.5 - cap1_x, y + 0.5 - cap1_y),
                    math.hypot(x + 0.5 - cap2_x, y + 0.5 - cap2_y),
                ) - r_half
            if d_arc < 1.0:
                col = mix(col, amber, 0.5 - d_arc)

            d_inner = r - 228.0
            if d_inner < 1.0:
                col = mix(col, sky, 0.5 - d_inner)

            d_ring = abs(r - 217.0) - 11.0
            if d_ring < 1.0:
                col = mix(col, blue, 0.5 - d_ring)

            d_chk = min(
                dist_segment(x + 0.5, y + 0.5, 395.0, 520.0, 478.0, 603.0),
                dist_segment(x + 0.5, y + 0.5, 478.0, 603.0, 635.0, 435.0),
            ) - 34.0
            if d_chk < 1.0:
                col = mix(col, blue, 0.5 - d_chk)

            raw.extend(col)

    ihdr = struct.pack("!IIBBBBB", SIZE, SIZE, 8, 2, 0, 0, 0)
    idat = zlib.compress(bytes(raw), level=6)
    return b"\x89PNG\r\n\x1a\n" + png_chunk(b"IHDR", ihdr) + png_chunk(b"IDAT", idat) + png_chunk(b"IEND", b"")


def main() -> None:
    root = Path(__file__).resolve().parent.parent
    target = root / "Resources" / "Assets.xcassets" / "AppIcon.appiconset" / "AppIcon.png"
    target.parent.mkdir(parents=True, exist_ok=True)
    data = render_icon_png()
    target.write_bytes(data)
    print(f"Generated {target} ({len(data)} bytes)")


if __name__ == "__main__":
    main()
