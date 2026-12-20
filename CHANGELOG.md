# Changelog

Alle relevanten Änderungen an **Alpine Drift** werden in dieser Datei nach [Semantic Versioning](https://semver.org/) dokumentiert.

## [0.5.1] - 2026-12-20

### Fixed
- `textures/vram_compression/import_etc2_astc=true` in `project.godot` für den Android-APK-Export aktiviert.

## [0.5.0] - 2026-12-20

### Added
- **Android-Support & Touch-/Neigungssteuerung:**
  - Automatischer **`Mobile`-Vulkan-Renderer** auf Android (`renderer/rendering_method.mobile="mobile"`, Desktop bleibt auf `Forward+`) sowie **Sensor-Querformat** (`window/handheld/orientation=4`).
  - Echtes **Multi-Touch-Overlay (`TouchControlsOverlay`)** mit Carve-Pads (`◀`/`▶`), Gas/Flip, Bremsen/Backflip, Sprung und Grab sowie optionaler **Neigungssteuerung (Accelerometer)**.
  - Automatische Android-Defaults (Performance-Profil, ausgeblendete Desktop-Auflösungs-/Vollbild-Optionen, kompaktes Touch-HUD ohne Überlappungen, Android-Zurück-Taste für Pause-Menü).
  - Vollständige Android-`.apk`-Build-Anleitung in `README.md`.

## [0.4.4] - 2026-12-20

### Added
- **Auflösungs-Auswahl im Hauptmenü** (720p, 900p, 1080p Full HD, 1440p QHD, 3440×1440 Ultrawide, 4K UHD) mit automatischer Speicherung, zentrierter Fenstergröße im Fenstermodus und angepasster 3D-Render-Skalierung (`scaling_3d_scale`) im Vollbildmodus.

## [0.4.3] - 2026-12-20

### Added
- **„Beenden“ / „Spiel beenden“-Button** im Hauptmenü und im Pause-Menü (wichtig für Vollbildmodus & kompilierte Windows-`.exe`).

## [0.4.2] - 2026-12-20

### Fixed
- **Rail- & Funbox-Grinding überarbeitet:** Jede Rail/Funbox besitzt nun eine angeschrägte Anfahrtsrampe; 3D-Geometrie und Grind-Pfad nutzen exakt dieselben 3D-Koordinaten (`p0 → p1`), das magnetische Einrasten funktioniert sowohl beim direkten Auffahren als auch beim Aufspringen, und seitliche Treffer unterhalb des Decks prallen nun solide ab (kein Hindurchfahren mehr).

## [0.4.1] - 2026-12-20

### Added
- **Dauerhafte Einstellungs-Speicherung (`user://alpine_drift_settings.json`):** Alle geänderten Optionen (Strecke, 1P/2P, Split-Screen-Layout, Eingabegeräte, Score/KI/Ghost, Spielgeschwindigkeit, Vollbild, Grafikstufe, Ton & Lautstärke) werden automatisch gespeichert und beim nächsten Start wiederhergestellt.

### Changed
- **Ferne Gebirgsmassive grafisch überarbeitet:** Einfache 6-seitige Kegelspitzen wurden durch drei organisch modellierte, mehrgipflige Alpen-Massive (`FastNoiseLite` Ridged-Multifractal) mit natürlichen Proportionen, scharfen Graten und steilheitsabhängiger Fels-/Schnee-Verteilung ersetzt.

## [0.4.0] - 2026-12-20

### Added
- **Rails & Funboxen mit Grinding-System:** 3D-Stahl-Rails und Snowpark-Funboxen auf allen Strecken (8 Stück im *Midnight Snowpark*), automatisches Einrasten beim Aufspringen, Boardslide-Pose, Funken-Partikel (`GPUParticles3D`), prozeduraler Metall-Grind-Sound, Rail-Pop und Combo-Punkte.
- **Backflips & Frontflips:** In der Luft über `W`/`S` bzw. Stick Hoch/Runter steuerbar und direkt mit Spins & Grabs kombinierbar.
- **Risk-Reward Abkürzungs- & Speed-Boost-Tore:** Leuchtende goldene Boost-Tore an engen Kurven-Ideallinien mit sofortigem Turbo-Boost, Turbo-Whoosh-Sound und Bonus-Punkten.
- **Live-Strecken-Minimap (`TrackMinimap`):** Vektor-Minimap unten links im HUD für jeden Spieler (1P & 2P Split-Screen) mit Kurvenverlauf, Start/Ziel, Boost-Toren, Spielern, KI-Gegnern, Ghost und Restdistanz bis zum Ziel.

## [0.3.1] - 2026-12-20

### Fixed
- GDScript-Warnung `SHADOWED_VARIABLE_BASE_CLASS` in `race_controller.gd` (`theme` → `track_theme`) behoben.

## [0.3.0] - 2026-12-20

### Added
- **Prozedurales Audio-System (`SoundManager`):** Geschwindigkeitsabhängiger Fahrtwind, Schnee-Carving-Rauschen, scharfes Eis-Kratzen sowie prozedurale SFX für Countdown, Sprung, Landung, Tricks, Checkpoints und Zieleinlauf (100 % eigenständig, MIT-kompatibel) inkl. Ton-Toggle & Lautstärke-Regler.
- **Alpine Atmosphäre:** Dynamischer Schneefall (`GPUParticles3D`) um jeden Spieler, Skilift-Masten entlang der Bergflanke und Holz-Berghütten mit warm leuchtenden Fenstern.
- **Einstellbare Spielgeschwindigkeit:** Stufenloser Regler (60 % – 140 %: Entspannt bis Turbo) im Hauptmenü, der Fahrphysik und Maximalgeschwindigkeit sauber skaliert.
- **Rekorde-/Ghost-Verwaltung:** Neuer Button „Rekorde / Ghosts löschen“ im Hauptmenü sowie Schema-Versionierung in `GameState`.

### Changed
- Alle Bäume und Steine direkt auf der präparierten Piste wurden entfernt – Hindernisse stehen nun ausschließlich abseits der Piste (Off-Piste / Wald).
- `Bestzeit-Ghost` ist standardmäßig ausgeschaltet (frei im Menü zuschaltbar).

## [0.2.0] - 2026-12-20

### Added
- **Natürliches alpines Bergflanken-Terrain** (`TrackData` + `TrackBuilder`): Asymmetrische Bergflanken mit offener Talseite und Panoramablick statt symmetrischer Pipe, mehrstufiges `FastNoiseLite`-Relief (FBM), rote/blaue Pisten-Begrenzungsstangen, orange Sicherheits-Fangnetze an Tal-Außenkurven sowie sanfte Off-Piste-Rückführung.
- **Steilheits-basiertes Fels-/Schnee-Blending** im `alpine_snow.gdshader`: Steile Hänge abseits der Piste zeigen automatisch alpines Granit-Gestein.
- **Artikulierter 3D-Snowboarder (`RiderRig`)**: Geschwungenes Twin-Tip-Snowboard mit Bindungen & Boots, 2-Gelenk-Kniebeugung, dynamische Balance-/Tuck-/Lande- & Indy-Grab-Animationen, Freeride-Rucksack, flatternder Schal und Helm mit Skibrille.
- **Checkpoint-Zwischenzeiten (Split-Deltas):** Live-Einblendung der Zwischenzeit inkl. grünem/rotem Delta zur eigenen Bestzeit sowie Speicherung der Rekord-Splits in `GameState`.
- **Lande- & Kollisions-Feedback:** Knie-Federung, einmaliger Schneewolken-Burst (`GPUParticles3D`) und subtiler Kamera-Punch bei Landungen und Hindernis-Kontakten.
- **Vollbildmodus & Grafik-Option:** Umschaltbar per `F11` / `Alt+Enter` sowie im Hauptmenü und Pause-Menü; zusätzliche Grafik-Stufe (SSAO, 4-Split-Schatten, MSAA) im Hauptmenü.

## [0.1.1] - 2026-12-20

### Fixed
- Whiteout-/Überbelichtungs-Problem im 3D-Rendering behoben: Nebel auf `FOG_MODE_DEPTH` (ab 130 m, `fog_sky_affect = 0.12`) umgestellt, Beleuchtung/Bloom kalibriert und Pisten-/Schnee-Kontrast im `alpine_snow.gdshader` deutlich verstärkt.
- `ChaseCamera` folgt nun der echten 3D-Hangneigung bergab, sodass Snowboarder, Piste, Bäume und Bergpanorama sauber im Bild liegen.
- `Esc` (Pause/Menü) und `R` (Neustart) auf direktes `_input()` umgestellt und anklickbaren **Pause / Menü**-Button oben in der Mitte ergänzt.
- Beide GDScript-Warnungen (`UNUSED_PARAMETER` in `snowboarder.gd` und `SHADOWED_VARIABLE_BASE_CLASS` in `hud_panel.gd`) beseitigt.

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
