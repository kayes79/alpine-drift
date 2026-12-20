# Changelog

Alle relevanten Änderungen an **Alpine Drift** werden in dieser Datei nach [Semantic Versioning](https://semver.org/) dokumentiert.

## [0.1.0] - 2026-12-20

### Added
- Initiales Godot-4-Projektgerüst (`Forward+` Vulkan Renderer, streng typisiertes GDScript, MIT-Lizenz).
- Drei auswählbare 3D-Abfahrtsstrecken mit eigenem Höhen-, Kurven-, Licht- und Biom-Profil:
  - **Alpine Pines** (Sonnige Tiefschnee-Piste, Einsteiger)
  - **Glacier Ridge** (Hochalpiner Gletscher mit Eis-Passagen, Mittel)
  - **Midnight Snowpark** (Nachtabfahrt unter Flutlicht mit Kickern, Anspruchsvoll)
- Custom Arcade-Snowboard-Physik mit Carving, Kanten-Grip (Schnee vs. Eis), Brems-Drift, Sprung-Aufladung, Air-Spins, Grabs und Clean-Landing-Boost.
- Prozeduraler 3D-Schnee-Shader (`alpine_snow.gdshader`) mit Schneeglitzer, Eis-Zonen, Carving-Spuren im Schnee und Schneepartikeln.
- **Singleplayer** & **2-Spieler Split-Screen** (vertikal oder horizontal umschaltbar).
- Flexible Eingabe-Zuweisung für **Gamepad** (Analog-Stick + Buttons) und **WASD** (inkl. Pfeiltasten und 2. Gamepad).
- Modulare Run-Optionen (einzeln zu- und abschaltbar): **Trick-/Score-Wertung**, **KI-Gegner** (Anzahl & Schwierigkeit) und **Bestzeit-Ghost** (lokal gespeichert).
