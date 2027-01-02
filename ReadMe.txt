LotsaWater v1.8.11 - DeQ Version
================================

Original screen saver by Dag Ågren (WAHa.06x36)
Apple Silicon port by DeQuevedo

LotsaWater puts your desktop under water. Raindrops send ripples
across the screen, bending the image underneath them. If you'd rather
watch the rain fall on a photograph, you can pick one of your own.

New in 1.8.11

The wave solver now processes up to 16 adjacent columns together. It reads
the wave tables in order and calculates refraction separately from colour
packing. The original wave equations and detail settings are unchanged.

New in v1.8.10 (DeQ Version, based on the original v1.8)

 * Runs natively on Apple Silicon Macs. No Rosetta required.
 * Uses Metal to draw the water, with the original wave simulation,
   refraction and reflections.
 * The simulation now reuses calculations shared by points in each
   column of the water surface. Same waves, less work for the CPU.
 * Smoother animation on two displays, even at different resolutions.
 * Fixed a brief glimpse of the background in one corner of the
   screen before the water filled the display.
 * If macOS won't let LotsaWater capture the desktop, it tries to use
   your wallpaper instead. If neither is available, it uses a gradient.
 * The optional clock is visible again in the upper right corner
   of each display.
 * Removed the extra picture box from Options. You can preview the
   screen saver in System Settings and still choose your own picture.

Installation

This independent build is signed locally (ad hoc) and has not been
notarized by Apple. macOS may block the downloaded screen saver.
You can also build it locally from the companion source archive.

Copy “LotsaWater - DeQ Version.saver” to ~/Library/Screen Savers/.
In Finder, press Command-Shift-G and paste the folder path above.

Open System Settings, go to Screen Saver and select LotsaWater - DeQ
Version. This version keeps its settings separate from the original.

In Options you can adjust the rain, water depth, detail and accuracy,
slow down the waves, dim the background or turn on the clock. To use
a photograph, select Custom and click Choose Image…

Tested on a Mac mini M2 running macOS 15.6 with two displays.

Earlier versions by Dag Ågren
-----------------------------

v1.8   Restored compatibility with OS X Mavericks.
v1.7   Improved desktop capture on Macs with several displays.
v1.6   Added Lion support. Required an Intel Mac running Leopard
       or later.
v1.5   Updated for Snow Leopard.
v1.4j  Added a Japanese translation by Christopher Li.
v1.4   Added Intel support, desktop dimming and an optional clock.

Original project and version history
https://wakaba.c3.cx/s/lotsablankers/lotsawater.html
