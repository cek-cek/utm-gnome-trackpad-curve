# utm-gnome-trackpad-curve

A pointer-acceleration curve that makes a Mac trackpad feel native in a GNOME Linux VM running under [UTM](https://mac.getutm.app/).

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="charts/curve-dark.svg">
  <img alt="Cursor speed for each finger speed: GNOME's default curve doubles every move faster than 1.3 units/ms, while this curve stays between 1.10× and 1.23× up to 12 units/ms." src="charts/curve-light.svg">
</picture>

## Why the trackpad feels wrong

While UTM captures the pointer, it forwards each macOS `mouseMoved` event's `deltaX`/`deltaY` to the VM as relative motion of its emulated mouse ([`VMMetalView.swift`](https://github.com/utmapp/UTM/blob/3d4b8d8cb1ce93a8b1a9610695c12487685f0c15/Platform/macOS/Display/VMMetalView.swift#L300-L311)). Those deltas have very likely already been through macOS's own trackpad acceleration; [how to check](#check-that-macos-shapes-the-motion-first).

GNOME then accelerates them a second time. Its default profile, libinput's *adaptive* curve at speed 0, passes slow moves through at about 1:1 and doubles everything faster than about 1.3 units/ms ([constants](https://gitlab.freedesktop.org/libinput/libinput/-/blob/030755f59ad359c99d9b664f861026b572544232/src/filter-mouse.c#L41-L44), [curve](https://gitlab.freedesktop.org/libinput/libinput/-/blob/030755f59ad359c99d9b664f861026b572544232/src/filter-mouse.c#L211-L280) in `filter-mouse.c`). The result:

- slow, precise moves feel fine, but fast swipes throw the cursor to the screen edge;
- the speed slider shifts both ends at once, so taming fast swipes ruins slow precision.

GNOME 51 is the first release that exposes libinput's *custom* profile: a curve you define point by point. Since macOS has already shaped the motion, the VM needs only a mild, nearly flat boost.

## The curve

| Finger speed (units/ms) | 2 | 4 | 6 | 8 | 10 | 12 |
|---|---|---|---|---|---|---|
| Cursor speed | 2.2 | 4.6 | 7.3 | 9.8 | 11.9 | 13.4 |
| Gain | 1.10× | 1.15× | 1.22× | 1.23× | 1.19× | 1.12× |

Precise moves stay close to 1:1, medium moves get the most boost, and the fastest swipes ease off so they land instead of overshooting. The values live in [`curve.conf`](curve.conf).

## Requirements

- **GNOME 51 or newer** (`gnome-shell --version`). Earlier schemas (49, 50) have no `custom-accel-config` key; `install.sh` checks for it.
- **UTM's QEMU backend.** Untested with the Apple Virtualization backend.
- **UTM capturing the pointer**, via its capture shortcut or its automatic-capture settings. Without capture UTM sends absolute positions to an emulated tablet: the VM cursor then simply follows the Mac's, and no curve applies.

The VM sees a mouse, not a touchpad, so GNOME's Touchpad settings don't apply. While the custom profile is active, the Mouse speed slider in Settings has no effect.

## Install

```bash
git clone https://github.com/cek-cek/utm-gnome-trackpad-curve.git
cd utm-gnome-trackpad-curve
./install.sh
```

It changes only the current user's GNOME mouse settings, needs no `sudo`, and takes effect immediately. The settings in place before the first install are saved; `./uninstall.sh` restores them. `./tune.sh show` confirms the curve is active; if a change in GNOME Settings switches the profile away from custom, run `./install.sh` again.

To do the same by hand:

```bash
gsettings set org.gnome.desktop.peripherals.mouse custom-accel-config \
  "{'pointer-step': <2.0>, 'pointer-speeds': <[0.0, 2.2, 4.6, 7.3, 9.8, 11.9, 13.4]>}"
gsettings set org.gnome.desktop.peripherals.mouse accel-profile 'custom'
```

## Tune it

Your trackpad, macOS tracking speed and screen size differ from mine, so treat the curve as a starting point. `tune.sh` changes the live curve by a percentage; each change is felt at once.

| Command | Changes |
|---|---|
| `./tune.sh all +5` | the whole curve |
| `./tune.sh slow -10` | the first two points: small, precise moves |
| `./tune.sh mid +3` | the points in between |
| `./tune.sh fast -5` | the last two points: fast swipes |
| `./tune.sh show` | nothing; prints the live curve |
| `./tune.sh undo` | reverts the last change; run it again to redo |
| `./tune.sh save` | writes the live curve to `curve.conf` |

What tuning this curve taught:

- **Test both ends after every change.** Changing one end shifts how the other feels.
- **Use small steps.** 2–5% is plenty; even 1% is noticeable, because every pixel of motion is multiplied.
- **"Too far" is not "too fast".** If moves feel the right speed but overshoot, lower the medium points rather than the whole curve.
- **Give your hand a day.** Your sense of the curve adapts after a change, so the first minutes mislead.
- **Leave the macOS tracking speed alone once tuned.** It is the first curve; this one sits on top.

After `./tune.sh save`, run `python3 tools/render_charts.py` to redraw the charts from `curve.conf`.

## Check that macOS shapes the motion first

The code shows that UTM forwards macOS's event deltas, not raw trackpad data. To see that those deltas are already processed: capture the pointer in UTM, then move the macOS **Tracking speed** slider (System Settings → Trackpad). If the VM cursor's speed changes, the VM is receiving motion macOS has already scaled; raw device data would ignore the slider. This shows scaling, not yet that the scaling grows with speed; the tuning above suggests it does.

## How the custom profile works

`pointer-speeds[i]` is the cursor speed for a finger speed of `i × pointer-step`, both in device units per millisecond. libinput interpolates linearly between points and extends the last segment beyond the last point ([`filter-custom.c`](https://gitlab.freedesktop.org/libinput/libinput/-/blob/030755f59ad359c99d9b664f861026b572544232/src/filter-custom.c#L141-L194)). Equal last two values would cap the speed. This curve keeps rising, but its last segment is flatter than 1:1, so the gain keeps falling past 12 units/ms: 1.06× at 14 and 1:1 at about 17.6, slower than the finger beyond that. In use that range is rare; add a point if your fastest flicks feel cut short.

The chart's default curve uses libinput's units of 1000-dpi counts per millisecond. That matches the custom profile's device units for the emulated USB mouse, which reports no DPI of its own, so libinput assumes 1000.

## Tested on

MacBook (Apple M4) · macOS tracking speed 2.5 of 3 · UTM (QEMU `virt-10.0` machine) · Ubuntu 26.10 · GNOME 51.0 · libinput 1.31.3

## License

[MIT](LICENSE)
