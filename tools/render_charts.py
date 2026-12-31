#!/usr/bin/env python3
"""Draw charts/curve-{light,dark}.svg: GNOME's default pointer acceleration
against the custom curve in curve.conf. Standard library only."""

import math
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent

THEMES = {
    "light": dict(bg="#ffffff", ink="#1f2328", mute="#59636e", rule="#d1d9e0",
                  curve="#cf222e", default="#8c959f", track="#eff2f5"),
    "dark": dict(bg="#0d1117", ink="#e6edf3", mute="#9198a1", rule="#30363d",
                 curve="#ff6a69", default="#6e7681", track="#161b22"),
}
FONT = "-apple-system, BlinkMacSystemFont, 'Segoe UI', Helvetica, Arial, sans-serif"
GAIN_ROWS = [0.5, 1, 2, 4, 8, 12]  # finger speeds shown in the gain panel


def load_curve():
    text = (ROOT / "curve.conf").read_text()
    value = lambda key: re.search(rf'^{key}="([^"]*)"', text, re.M).group(1)
    return float(value("POINTER_STEP")), [float(v) for v in value("POINTER_SPEEDS").split()]


def default_factor(v):
    """libinput's adaptive mouse profile at GNOME's default speed (0.0),
    pointer_accel_profile_linear() in src/filter-mouse.c. v in units/ms."""
    if v < 0.07:
        factor = 10 * v + 0.3
    elif v < 0.4:
        factor = 1.0
    else:
        factor = 1.1 * (v - 0.4) + 1
    return min(2.0, factor)


def custom_out(v, step, speeds):
    """Linear interpolation between curve points; past the last point libinput
    extends the last segment."""
    i = min(int(v / step), len(speeds) - 2)
    x0 = i * step
    return speeds[i] + (speeds[i + 1] - speeds[i]) * (v - x0) / step


def render(theme, step, speeds):
    c = THEMES[theme]
    W, H = 1200, 620
    xmax = step * (len(speeds) - 1)
    ymax = 4 * math.ceil(max(xmax * default_factor(xmax), speeds[-1]) / 4)

    # Left panel: speed curves.
    L, R, T, B = 70, 600, 96, 540
    px = lambda x: L + x / xmax * (R - L)
    py = lambda y: B - y / ymax * (B - T)
    o = [f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 {W} {H}" width="{W}" height="{H}" '
         f'font-family="{FONT}" role="img" aria-label="GNOME default pointer acceleration '
         f'compared with the custom curve">',
         f'<rect width="{W}" height="{H}" rx="12" fill="{c["bg"]}"/>',
         f'<text x="{L - 40}" y="44" font-size="24" font-weight="600" fill="{c["ink"]}">'
         f'Cursor speed for each finger speed</text>',
         f'<text x="{L - 40}" y="72" font-size="16" fill="{c["mute"]}">'
         f'GNOME\'s default doubles every move faster than 1.3 units/ms</text>']
    for y in range(0, ymax + 1, 4):
        o.append(f'<line x1="{L}" x2="{R}" y1="{py(y):.1f}" y2="{py(y):.1f}" stroke="{c["rule"]}"/>')
        o.append(f'<text x="{L - 12}" y="{py(y) + 5:.1f}" font-size="15" text-anchor="end" '
                 f'fill="{c["mute"]}">{y}</text>')
    for x in range(0, int(xmax) + 1, 2):
        o.append(f'<text x="{px(x):.1f}" y="{B + 26}" font-size="15" text-anchor="middle" '
                 f'fill="{c["mute"]}">{x}</text>')
    o.append(f'<text x="{(L + R) / 2}" y="{B + 56}" font-size="15" text-anchor="middle" '
             f'fill="{c["mute"]}">Finger speed (device units/ms)</text>')

    samples = [i * xmax / 400 for i in range(401)]
    path = lambda f: "M" + " L".join(f"{px(v):.1f},{py(f(v)):.1f}" for v in samples)
    o.append(f'<path d="M{px(0)},{py(0)} L{px(xmax):.1f},{py(xmax):.1f}" stroke="{c["mute"]}" '
             f'stroke-width="1.5" stroke-dasharray="6 6" fill="none"/>')
    o.append(f'<path d="{path(lambda v: v * default_factor(v))}" stroke="{c["default"]}" '
             f'stroke-width="3" fill="none"/>')
    o.append(f'<path d="{path(lambda v: custom_out(v, step, speeds))}" stroke="{c["curve"]}" '
             f'stroke-width="4" fill="none" stroke-linejoin="round"/>')
    for i, s in enumerate(speeds[1:], 1):
        o.append(f'<circle cx="{px(i * step):.1f}" cy="{py(s):.1f}" r="5" fill="{c["curve"]}"/>')

    labels = [(xmax * default_factor(xmax), "GNOME default", c["default"], "600"),
              (speeds[-1], "This curve", c["curve"], "700"),
              (xmax, "1:1", c["mute"], "400")]
    placed = []
    for y, text, color, weight in sorted(labels, key=lambda l: -l[0]):
        ly = py(y) + 5
        for prev in placed:  # keep labels at least 20px apart
            ly = max(ly, prev + 20)
        placed.append(ly)
        o.append(f'<text x="{R + 10}" y="{ly:.1f}" font-size="16" font-weight="{weight}" '
                 f'fill="{color}">{text}</text>')

    # Right panel: gain (cursor speed ÷ finger speed) per finger speed.
    GL, GR, gmax = 800, 1160, 2.2
    o.append(f'<text x="{GL - 20}" y="{T + 4}" font-size="18" font-weight="600" fill="{c["ink"]}">'
             f'Gain (cursor ÷ finger speed)</text>')
    row_h = (B - T - 30) / len(GAIN_ROWS)
    gx = lambda g: GL + 44 + g / gmax * (GR - GL - 44 - 60)
    for k, v in enumerate(GAIN_ROWS):
        top = T + 30 + k * row_h
        o.append(f'<text x="{GL - 20}" y="{top + row_h / 2 + 5:.1f}" font-size="15" '
                 f'fill="{c["mute"]}">{v:g}</text>')
        for j, (g, color) in enumerate([(default_factor(v), c["default"]),
                                        (custom_out(v, step, speeds) / v, c["curve"])]):
            y = top + row_h / 2 - 15 + j * 16
            o.append(f'<rect x="{gx(0)}" y="{y:.1f}" width="{gx(gmax) - gx(0):.1f}" height="12" '
                     f'rx="3" fill="{c["track"]}"/>')
            o.append(f'<rect x="{gx(0)}" y="{y:.1f}" width="{gx(g) - gx(0):.1f}" height="12" '
                     f'rx="3" fill="{color}"/>')
            o.append(f'<text x="{GR}" y="{y + 11:.1f}" font-size="15" text-anchor="end" '
                     f'font-weight="{600 if j else 400}" fill="{color}">{g:.2f}×</text>')
        o.append(f'<line x1="{gx(1):.1f}" x2="{gx(1):.1f}" y1="{top + row_h / 2 - 19:.1f}" '
                 f'y2="{top + row_h / 2 + 17:.1f}" stroke="{c["ink"]}" stroke-width="2"/>')
    o.append(f'<text x="{GL - 20}" y="{B + 26}" font-size="14" fill="{c["mute"]}">'
             f'Grey: GNOME default. Red: this curve. Tick: 1:1.</text>')
    o.append(f'<text x="{GL - 20}" y="{B + 50}" font-size="14" fill="{c["mute"]}">'
             f'Finger speed in device units/ms.</text>')
    o.append("</svg>")
    return "\n".join(o) + "\n"


def main():
    step, speeds = load_curve()
    for theme in THEMES:
        out = ROOT / "charts" / f"curve-{theme}.svg"
        out.write_text(render(theme, step, speeds))
        print(f"wrote {out.relative_to(ROOT)}")


if __name__ == "__main__":
    main()
