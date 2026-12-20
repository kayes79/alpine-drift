# Alpine Drift

Ein schnelles **3D-Arcade-Snowboard-Spiel** gebaut mit **Godot 4 (`Forward+` Vulkan Renderer)** und **GDScript** – mit mehreren auswählbaren Abfahrtsstrecken, **Singleplayer** und lokalem **2-Spieler-Split-Screen** (Gamepad + WASD).

## Features (v0.1.0)

- **3 auswählbare Abfahrtsstrecken:**
  - **Alpine Pines** – Sonnige Tiefschnee-Piste mit weiten Kurven und Tannenwald (Einfach)
  - **Glacier Ridge** – Steiler Gletscher-Kamm mit schnellen, rutschigen Eis-Zonen (Mittel)
  - **Midnight Snowpark** – Nachtabfahrt unter Flutlicht mit großen Kickern für Sprünge & Tricks (Anspruchsvoll)
- **Singleplayer & 2P Split-Screen:** Vertikaler (Links/Rechts) oder horizontaler (Oben/Unten) Split-Screen.
- **Modulare Optionen (frei zu- & abschaltbar):**
  - **Score- / Trick-System:** Spins, Grabs, Lande-Bonus & Live-Punktezähler
  - **KI-Gegner:** 1–3 Bots mit einstellbarer Schwierigkeit (Leicht / Mittel / Schwer)
  - **Bestzeit-Ghost:** Transparenter Geist der eigenen Rekord-Abfahrt je Strecke
- **Steuerung:** Ein Spieler per **Gamepad**, der andere per **WASD** (jederzeit im Menü frei zuweisbar oder tauschbar; zusätzlich Pfeiltasten & 2. Gamepad unterstützt).

## Steuerung

| Aktion | Gamepad | Tastatur (WASD) | Tastatur (Pfeiltasten) |
| :--- | :--- | :--- | :--- |
| **Carven / Lenken** | Linker Stick / D-Pad | `A` / `D` | `←` / `→` |
| **Beschleunigen / Brems-Drift** | Stick Hoch / Runter oder RT / LT | `W` / `S` | `↑` / `↓` |
| **Ducken & Springen (gedrückt halten & loslassen)** | `A` (unten) | `Leertaste` | `Enter` / `Rechts-Shift` |
| **Air-Grab (in der Luft)** | `RB` / `B` | `Shift` oder `E` | `Strg` (rechts) |
| **Vollbild umschalten** | – | `F11` / `Alt+Enter` | `F11` / `Alt+Enter` |
| **Neustart / Pause-Menü** | `Start` / `Select` | `R` / `Esc` | `R` / `Esc` |

## Windows-`.exe` kompilieren

1. Im Godot-Editor einmalig: **Editor → Export-Vorlagen verwalten… → Herunterladen und installieren**.
2. **Projekt → Exportieren… → Hinzufügen… → Windows Desktop**.
3. Optional **PCK einbetten (Embed PCK)** aktivieren (erzeugt eine einzige eigenständige `AlpineDrift.exe`).
4. **Projekt exportieren…** → z. B. nach `builds/AlpineDrift.exe` speichern.

## Godot 4 installieren & Projekt starten

1. **Godot 4 (Standard-Edition, GDScript)** herunterladen (Version **4.3 oder neuer** empfohlen):
   - Offizieller Download: https://godotengine.org/download/windows/
   - Oder per Windows-Paketmanager (`winget`) in PowerShell:
     ```powershell
     winget install GodotEngine.GodotEngine
     ```
   *(Hinweis: Die normale „Godot Engine“-Edition reicht aus – die .NET-Edition wird nicht benötigt.)*
2. **Godot 4** öffnen → **Importieren** → `project.godot` in diesem Ordner auswählen → **Importieren & Bearbeiten**.
3. Mit **F5** (oder dem Play-Button oben rechts) **Alpine Drift** starten!

## Projektstruktur

```text
alpine-drift/
├── assets/shaders/         # Custom Forward+ Schnee- & Eis-Shader
├── scenes/                 # Haupt-, Menü- und Renn-Szenen (.tscn)
├── scripts/
│   ├── core/               # GameState (Autoload), RunConfig, Streckenkatalog
│   ├── track/              # Spline-Datenmodell & prozeduraler 3D-Streckenbau
│   ├── player/             # InputProvider (Gamepad/WASD/AI), Snowboard-Physik, Kamera
│   └── ui/                 # Menü, Split-Screen-Controller, HUD
├── LICENSE                 # MIT-Lizenz
├── THIRD_PARTY_LICENSES.md # Lizenz-Dokumentation externer Assets
└── CHANGELOG.md            # Versionshistorie
```

## Lizenz

Dieses Projekt steht unter der [MIT-Lizenz](LICENSE). Details zu Engine und Assets siehe [THIRD_PARTY_LICENSES.md](THIRD_PARTY_LICENSES.md).
