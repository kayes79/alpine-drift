# Alpine Drift – Projekt-Leitfaden

## Überblick
**Alpine Drift** ist ein 3D-Arcade-Snowboard-Spiel in **Godot 4** (`Forward+` Vulkan Renderer) mit **streng typisiertem GDScript**.

## Architektur-Regeln
- **Strenge Typisierung:** Alle Variablen, Parameter und Rückgabewerte in GDScript explizit typisieren (`var speed: float = 0.0`, `func update(delta: float) -> void:`).
- **Modulare Run-Konfiguration:** Spielmodi und Zusatzoptionen (Score-Attack/Tricks, KI-Gegner, Bestzeit-Ghost, Split-Screen-Layout, Steuerung) laufen zentral über `RunConfig` (`scripts/core/run_config.gd`) und sind frei kombinierbar.
- **Analytische Pisten-Physik:** Die Abfahrts-Physik nutzt den deterministischen Spline-/Querschnitt-Sampler in `TrackData` (`scripts/track/track_data.gd`), damit Carving, Eis-Grip und Sprünge auch bei hohen Geschwindigkeiten sauber und ruckelfrei bleiben.
- **Split-Screen:** Läuft über zwei `SubViewportContainer`/`SubViewport`-Nodes, die sich denselben `World3D` teilen (`sub_viewport_2.world_3d = sub_viewport_1.world_3d`).
- **Lizenz-Hygiene:** Projekt steht unter MIT-Lizenz (später für Public-Release vorgesehen). Externe Assets nur mit kompatibler Lizenz (CC0, MIT, CC-BY-4.0, SIL OFL) aufnehmen und in `THIRD_PARTY_LICENSES.md` dokumentieren.
- **Changelog:** Relevante Code- und Feature-Änderungen immer in `CHANGELOG.md` eintragen.
