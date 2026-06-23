# Riyaz Analyzer Pro

An accessible, ultra-precise real-time audio analysis dashboard designed for Hindustani Classical vocalists to monitor scale stability and microtonal cents deviation.

## Key Features
* **High-Visibility Interface:** Optimized layout with a massive, high-contrast block gauge tailored for far-distance viewing without glasses.
* **Continuous Multi-Octave Tuning:** A completely seamless, unbroken 24-note scale range from Low G2 to High F#4 that fits any vocal register.
* **Microtonal Real-Time Analysis:** Tracks active pitch frequency (Hz) and displays immediate cents deviation with smooth, dynamic color-tiering.
* **Stability Graph:** Downscaled historical rolling timeline to check tone steadiness over extended holds (*shaddaj* holding).

## Project Architecture
* `lib/main.dart`: High-visibility HUD layout, adaptive scale directories, and custom custom-painted UI components.
* `lib/audio/`: Core digital signal processing frameworks, pitch detection autocorrelation algorithms, and real-time audio intake pipelines.
