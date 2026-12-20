# Alpine Drift

Ein schnelles **3D-Arcade-Snowboard-Spiel** gebaut mit **Godot 4 (`Forward+` Vulkan Renderer)** und **GDScript** – mit mehreren auswählbaren Abfahrtsstrecken, **Singleplayer** und lokalem **2-Spieler-Split-Screen** (Gamepad + WASD).

## Features (v0.4.0)

- **3 auswählbare Abfahrtsstrecken:**
  - **Alpine Pines** – Sonnige Tiefschnee-Abfahrt mit weiten Kurven, Tannenwald & Funboxen (Einfach)
  - **Glacier Ridge** – Steiler Gletscher-Kamm mit rutschigen Eis-Passagen, Rails & Abkürzungs-Toren (Mittel)
  - **Midnight Snowpark** – Flutlicht-Nachtabfahrt mit 14 Kickern & 8 Rails/Funboxen für Tricks & Combos (Anspruchsvoll)
- **Natürliches alpines Bergflanken-Terrain:** Asymmetrische Berghänge mit offener Talseite, automatischem Fels-/Schnee-Shader, Pistenstangen, Fangnetzen, Skiliften, Berghütten und dynamischem Schneefall.
- **Artikulierter 3D-Snowboarder:** Twin-Tip-Snowboard, Bindungen, 2-Gelenk-Kniebeugung, Carving-, Tuck-, Lande-, Boardslide- und Grab-Animationen.
- **Tricks, Grinding & Abkürzungen:** Spins, Backflips, Frontflips, Indy Grabs, Rail-/Funbox-Grinding mit Funkenflug und riskante Turbo-Boost-Tore.
- **Singleplayer & 2P Split-Screen:** Vertikal (Links/Rechts) oder horizontal (Oben/Unten) mit Live-Strecken-Minimap, Checkpoint-Zwischenzeiten und einstellbarer Spielgeschwindigkeit (60 % – 140 %).
- **Modulare Optionen (frei zu- & abschaltbar):** Score-/Trick-System, KI-Gegner (1–3 Bots, 3 Stufen) und Bestzeit-Ghost.
- **Prozedurales Audio-System:** Fahrtwind, Schnee-Carving, Eis-Kratzen, Metall-Rail-Grind und Event-SFX (100 % eigenständig, MIT-lizenziert).
- **Steuerung:** Ein Spieler per **Gamepad**, der andere per **WASD** (jederzeit im Menü frei zuweisbar oder tauschbar; zusätzlich Pfeiltasten & 2. Gamepad unterstützt).

## Steuerung

| Aktion | Gamepad | Tastatur (WASD) | Tastatur (Pfeiltasten) |
| :--- | :--- | :--- | :--- |
| **Carven / Air-Spins** | Linker Stick / D-Pad | `A` / `D` | `←` / `→` |
| **Tempo / Bremsen / Back- & Frontflips (in der Luft)** | Stick Hoch/Runter oder RT/LT | `W` / `S` | `↑` / `↓` |
| **Ducken & Springen / Rail-Pop** | `A` (unten) | `Leertaste` | `Enter` |
| **Air-Grab (in der Luft)** | `RB` / `B` | `Shift` oder `E` | `Strg` (rechts) |
| **Vollbild umschalten** | – | `F11` / `Alt+Enter` | `F11` / `Alt+Enter` |
| **Neustart / Pause-Menü** | `Start` / `Select` | `R` / `Esc` | `R` / `Esc` |

## Windows-`.exe` kompilieren

1. Im Godot-Editor einmalig: **Editor → Export-Vorlagen verwalten… → Herunterladen und installieren**.
2. **Projekt → Exportieren… → Hinzufügen… → Windows Desktop**.
3. Optional **PCK einbetten (Embed PCK)** aktivieren (erzeugt eine einzige eigenständige `AlpineDrift.exe`).
4. **Projekt exportieren…** → z. B. nach `builds/AlpineDrift.exe` speichern.

## Android-`.apk` kompilieren

Alpine Drift wechselt auf Android automatisch in den **`Mobile`**-Vulkan-Renderer, sperrt auf **Sensor-Querformat**, aktiviert **Multi-Touch- & optionale Neigungssteuerung** und unterstützt Bluetooth-Gamepads.

### Einmalige Voraussetzungen auf Windows
1. **OpenJDK 17** installieren (z. B. per PowerShell: `winget install EclipseAdoptium.Temurin.17.JDK`).
2. **Android SDK** installieren (über **Android Studio** → *SDK Manager* → Android SDK Platform-Tools & Build-Tools, oder über die Google `android` CLI).
3. Debug-Keystore erstellen (einmalig per PowerShell, falls Android Studio keinen angelegt hat):
   ```powershell
   keytool -keyalg RSA -genkeypair -alias androiddebugkey -keypass android -keystore debug.keystore -storepass android -dname "CN=Android Debug,O=Android,C=US" -validity 9999 -deststoretype pkcs12
   ```
4. In **Godot 4**: **Editor → Editor-Einstellungen → Export → Android** → Pfade zu **Java SDK (JDK 17)**, **Android SDK** und `debug.keystore` eintragen.

### APK exportieren
1. **Projekt → Exportieren… → Hinzufügen… → Android**.
2. Architektur **arm64-v8a** aktivieren (Standard für moderne Android-Geräte) und einen eindeutigen Paketnamen setzen (z. B. `com.alpinedrift.game`).
3. **Projekt exportieren…** → `builds/AlpineDrift.apk` speichern und aufs Smartphone kopieren (oder via `adb install builds/AlpineDrift.apk` installieren).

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
