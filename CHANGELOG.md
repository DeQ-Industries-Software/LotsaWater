# Changelog

## 1.8.11 · Faster wave simulation

The wave solver now processes up to 16 adjacent columns together. It reads
the wave tables in order and calculates refraction separately from colour
packing. The original wave equations and detail settings are unchanged.

On an Apple M2, the default 48 × 48 grid with 16 modes per axis took
13.19 µs per step, down from 34.44 µs (61.7% less time). This measures
CPU simulation and refraction only. Each result is the median of five
800-step runs with a single drop. Heights, normals, texture coordinates
and colours matched byte for byte over 20 steps at each of the 30 detail
and accuracy combinations.

## 1.8.10 · Metal on Apple Silicon

Introduced native Metal rendering and shared wave calculations across each column. See [the original release notes](ReadMe.txt) for display and clock fixes.
