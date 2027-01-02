# LotsaWater · DeQ Version

**Classic software. Modern hardware.**

Raindrops fall on your desktop and the ripples bend the image beneath them.
This independent port of [Dag Ågren’s LotsaWater 1.8](https://wakaba.c3.cx/s/lotsablankers/lotsawater.html)
runs natively on Apple Silicon. It keeps the original wave simulation and
uses Metal to draw the water.

[Download LotsaWater 1.8.11 for Apple Silicon](https://github.com/DeQ-Industries-Software/LotsaWater/releases/download/v1.8.11/LotsaWater-DeQ-1.8.11-arm64-local.zip)
 · [Source and checksums](https://github.com/DeQ-Industries-Software/LotsaWater/releases/tag/v1.8.11)

## Install 1.8.11

The downloadable build uses an ad hoc signature and has not been notarized
by Apple. macOS may block it. You can build from source instead.

1. Extract the ARM64 ZIP and copy **LotsaWater - DeQ Version.saver** into
   `~/Library/Screen Savers/` using Finder’s **Go to Folder**.
2. Select **LotsaWater - DeQ Version** in System Settings → Screen Saver.
3. Open **Options** to adjust the rain, depth, detail, clock and background.
   If desktop capture is unavailable, the saver tries your wallpaper, then
   a gradient. Choose **Custom** to use a photograph.

Tested on macOS 15.6 with a Mac mini M2 and two displays. The build targets
macOS 13 or later. Earlier macOS releases have not been tested.

## Build locally

Install Xcode Command Line Tools and Python 3, then run from the project root

```sh
bash experiments/metal/build.sh --release
```

The signed module appears in `build/LotsaWater - DeQ Version.saver`.
The script does not install it. See [build notes](BUILD.txt) for the source layout.

## What changed in 1.8.11

The wave solver now processes up to 16 adjacent columns together. It reads
the wave tables in order and calculates refraction separately from colour
packing. The original wave equations and detail settings are unchanged.

See the [changelog](CHANGELOG.md) for measurements and test conditions.

## Earlier Metal improvements in 1.8.10

The simulation reuses intermediate results across each column of the water
surface. The renderer preserves the original refraction and reflections.
See the [version history](ReadMe.txt) for the display and clock fixes.

In a 30-second test per renderer on the M2, the same harness drove two
60 Hz displays at 3440 × 1440 and 1920 × 1200.

| Measurement | OpenGL | Metal |
| --- | ---: | ---: |
| Process CPU as a percentage of one core | 37.8% | 14.0% |
| Render callback intervals over 20 ms out of 1,800 | 33 | 6 |
| Peak resident memory | 516.6 MiB | 522.3 MiB |

These development measurements count callback delays, not missed display frames.
CPU figures exclude WindowServer and GPU work.

## Credits and rights

Original screen saver by Dag Ågren (WAHa.06x36). Japanese translation by
Christopher Li. Apple Silicon adaptation by DeQuevedo.

The [original author](https://wakaba.c3.cx/s/lotsablankers/lotsawater.html)
places his work in the public domain unless otherwise indicated.
Preserve any specific notices in the included sources. This independent
release does not imply endorsement by the original author.
