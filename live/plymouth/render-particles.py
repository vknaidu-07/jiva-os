"""Render the original Jiva particle loop for Plymouth's native animation plugin."""

import math
from pathlib import Path
from random import Random

from PIL import Image, ImageDraw, ImageFont


ROOT = Path(__file__).resolve().parent
SIZE = 2
WIDTH, HEIGHT = 356, 292
RADIUS = 110
FRAME_COUNT = 72
GOLDEN_ANGLE = math.pi * (3 - math.sqrt(5))


def seed_points(count):
    random = Random(35)
    points = []
    for index in range(count):
        y = 1 - 2 * (index + 0.5) / count
        azimuth = (index * GOLDEN_ANGLE) % math.tau
        radius = math.sqrt(1 - y * y)
        points.append((math.cos(azimuth) * radius, y, math.sin(azimuth) * radius,
                       azimuth, random.random(), random.random()))
    return points


def render(phase, points, wordmark):
    frame = wordmark.copy()
    draw = ImageDraw.Draw(frame)
    angle = -0.26 + math.sin(phase) * 0.18
    rotation_sin, rotation_cos = math.sin(angle), math.cos(angle)
    visible = []
    for x, y, z, azimuth, color_seed, wind_seed in points:
        fold = azimuth * 2 + y * 4.4 + math.sin(phase) * 0.88
        wave = math.sin(fold)
        radius = 0.89 + wave * 0.13
        surface_x = (x * rotation_cos + z * rotation_sin) * radius
        surface_z = (-x * rotation_sin + z * rotation_cos) * radius
        surface_y = y * (0.98 + math.cos(fold) * 0.09)
        twist = -0.23 + math.sin(y * 2.35 + phase) * 0.25
        skew, tilt = math.sin(twist), math.cos(twist)
        perspective = 3.8 / (3.8 - surface_z)
        px = WIDTH * 0.5 + (surface_x * tilt - surface_y * skew) * RADIUS * perspective
        py = 123 + (surface_y * tilt + surface_x * skew) * RADIUS * perspective
        depth = (surface_z + 1) * 0.5
        opacity = (0.32 + depth * 0.47 + max(0, wave) ** 3 * 0.25) * (0.28 + depth * 0.72)
        red = color_seed < 0.28 or (wave > 0.66 and wind_seed < 0.55)

        if wind_seed < 0.16 and x > -0.18:
            age = (phase / math.tau + color_seed * 73.4) % 1
            px += age * age * (20 + color_seed * 44)
            py -= age * age * 23
            opacity *= (1 - age) * min(1, age * 12)
            red = True

        dot = 0.55 + depth * 0.61 + max(0, wave) * 0.14
        rgb = (243, 53, 66) if red else (180, 178, 185)
        visible.append((surface_z, px, py, dot, (*rgb, round(255 * opacity))))

    for _, px, py, dot, rgba in sorted(visible):
        draw.ellipse(((px - dot) * SIZE, (py - dot) * SIZE, (px + dot) * SIZE, (py + dot) * SIZE), fill=rgba)
    return frame.resize((WIDTH, HEIGHT), resample=Image.Resampling.LANCZOS)


def main():
    wordmark = Image.new('RGBA', (WIDTH * SIZE, HEIGHT * SIZE))
    draw = ImageDraw.Draw(wordmark)
    font_path = ROOT.parent.parent / 'plasma/contents/fonts/Michroma-Regular.ttf'
    font = ImageFont.truetype(str(font_path), 18 * SIZE)
    label = 'J I V A'
    draw.text((WIDTH * SIZE / 2, 264 * SIZE), label, font=font, anchor='mm', fill=(231, 229, 234, 255))
    points = seed_points(900)
    frames = ROOT / 'frames'
    frames.mkdir(exist_ok=True)
    for index in range(FRAME_COUNT):
        frame = render(math.tau * index / FRAME_COUNT, points, wordmark)
        frame.save(frames / f'throbber-{index + 1:04d}.png', optimize=True)


if __name__ == '__main__':
    main()
