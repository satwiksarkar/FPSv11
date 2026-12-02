# FPSLabGame — Project VANGUARD
### *A 3D Voxel Tactical FPS & LAN Co-op Game in C++17, Qt 6.11.1 & Qt Quick 3D*

[![Qt Version](https://img.shields.io/badge/Qt-6.11.1-green.svg)](https://www.qt.io/)
[![C++ Standard](https://img.shields.io/badge/C%2B%2B-17-blue.svg)](https://isocpp.org/)
[![Graphics](https://img.shields.io/badge/Graphics-Qt_Quick_3D-orange.svg)](https://doc.qt.io/qt-6/qtquick3d-index.html)
[![Multiplayer](https://img.shields.io/badge/Multiplayer-LAN_UDP_(2--4P)-purple.svg)](#6-lan-co-op-multiplayer)
[![Platform](https://img.shields.io/badge/Platform-Windows_x64-lightgrey.svg)](https://www.microsoft.com/)

---

## 1. Executive Summary

**FPSLabGame — Project VANGUARD** is a 3D tactical first-person shooter built from the ground up in **C++17** and **Qt 6.11.1** (**QtQuick**, **QtQuick3D**, **QtMultimedia**, **QtNetwork**). Inside a compromised 2039 weapons research facility seized by the rogue **VANGUARD** AI core, players fight solo or cooperatively over LAN (2–4 players) across three sectors—solving engineering puzzles, unlocking access keys and weapons, battling autonomous **Drones** and armored **Sentinels**, and destroying the Logic Core cooling system before the 20-minute mission clock expires.

### Key Technical Features
* **GPU Hardware Instancing (`TileMapInstancing`)**: Packs modular 3D voxel geometry and deterministic per-tile color tinting into `QQuick3DInstancing` buffers, drawing entire level layers in minimal GPU draw calls.
* **Hybrid DDA & Obstacle Raycasting (`GameWorld`, `CollisionSystem`)**: Combines grid Digital Differential Analysis (DDA) traversal with axis-separated sub-stepped AABB collision sliding across multi-height corridors and low crawl ducts.
* **Room-Wide Aggro & Zero-Alloc BFS AI (`EnemyManager`, `Enemy`)**: Pre-allocates a 30-entity pool with zero-allocation 2D BFS pathfinding, flood-fill room awareness, and 10-block open-route detection.
* **Three Weapons & Procedural Viewmodel Animations**: Features an **AK-47 Tactical Rifle**, **Plasma Repeater**, and single-shot break-action **Shotgun** with multi-phase QML keyframed reload rigs.
* **Custom GLSL Corridor Shaders (`dark_hallway.vert/.frag`)**: Screen-space vignette and toggleable flashlight radial cone clamped to a playable visibility floor.
* **Host-Authoritative LAN Co-op (`NetworkManager`)**: UDP discovery beacons, 4-digit lobby codes, 20 Hz enemy sync, 5 Hz world snapshots, multi-target enemy AI, and teammate Downed/Revive recovery.
* **Tactical HUD, Live Minimap & Briefings**: Real-time `[M]` expandable 2D minimap, opening 5-panel prologue (`IntroSlideshow.qml` + `prologue_final.flac`), and per-sector tactical briefing slides (`LevelBriefingOverlay.qml`).

---

## 2. How to Build & Run

### Prerequisites
* **Qt 6.11.1** (`Desktop Qt 6.11.1 MinGW 64-bit` with **Quick**, **Quick3D**, **Multimedia**, and **Network**)
* **MinGW-w64 13.1.0 (64-bit)**, **CMake 3.22+**, and **Ninja**

### Option A: Qt Creator
1. Open [CMakeLists.txt](CMakeLists.txt) via **File → Open File or Project...**.
2. Select kit **`Desktop Qt 6.11.1 MinGW 64-bit`** and click **Configure Project**.
3. Press **`Ctrl + R`** (or click **Run**). CMake automatically builds `FPSLabGame` and copies `assets/` alongside the executable.

### Option B: Standalone / Two-Player Local Test (Windows)
* **Single Player**: Run [RunGame.bat](RunGame.bat) or `launch_game.bat`.
* **Two-Player Co-op on One PC**: Run [RunMultiplayer2Players.bat](RunMultiplayer2Players.bat) (launches Host + Client windows; Host creates a lobby and Client joins via `127.0.0.1` or the 4-digit lobby code).

---

## 3. Campaign Progression & 3-Level Overview

```mermaid
flowchart LR
    Prologue["Opening Prologue (vg1-vg5)"] --> Brief1["Level Briefing Overlay"]
    Brief1 --> L1["Level 1: Fabrication Floors (48x48) — Puzzles & K1-K4 Keys"]
    L1 -->|"Override Code at Exit Lift (Tile 4)"| L2["Level 2: The Armory (64x64) — Shotgun, Cache & Ambush"]
    L2 -->|"Descent Shaft (Tile 6)"| L3["Level 3: Logic Core Arena (40x40) — 4 Cooling Vents"]
    L3 -->|"Destroy All 4 Vents (150 HP ea)"| Win["Extraction & Victory (Tile 11)"]
```

* **Level 1 — Fabrication Floors (`48 × 48` Grid)**:
  Explore connected sectors guarded by Drones and Sentinels, complete four environmental puzzles (**Cargo Warehouse Crane / Riddle**, **Power Routing Circuit & Overhead Relays / Laser Cage**, **Security Terminal & Admin Clues**, and **Coolant Regulation**) to collect **Access Keys `K1`–`K4`**, and unlock the **Exit Elevator (`Tile 4`)**.
* **Level 2 — The Armory (`64 × 64` Grid)**:
  Heavy corridor engagements against Sentinels (`200 HP`) and ranged/melee Drones (`40 HP`), featuring **The Cache (`Tile 7`)** for the **Plasma Repeater**, unlockable **Tactical Shotgun**, **Crossfire Ambush (`Tile 8`)**, and the **Descent Shaft (`Tile 6`)**.
* **Level 3 — VANGUARD Mainframe (`40 × 40` Grid)**:
  Open radial boss chamber anchored by the shielded Logic Core. Destroy **four Cooling Vents (`150 HP` each)** while holding off perimeter Drone reinforcements spawning every `5.0 s`, then extract via **Tile 11**.

---

## 4. Controls & Arsenal

### Player Controls
| Input | Action | Details |
|:-----:|:-------|:--------|
| **`W / A / S / D`** | Move & Strafe | Camera-relative XZ movement (`300 u/s` walk) |
| **`Shift`** | Sprint | Fast sprint movement (`450 u/s`) |
| **`Space`** | Jump | Upward velocity `380 u/s` (`980 u/s²` gravity) |
| **`C`** / **`Ctrl` (`Z`)** | Crouch / Crawl | Smooth eye-height lerp (`160 → 90 → 45 u`; crawl shrinks radius to `26 u` for ducts) |
| **`Mouse`** | 360° Look | Unbounded yaw; pitch clamped to `[-80°, +80°]` |
| **`Left Click`** | Fire Weapon | Fires equipped hitscan firearm |
| **`Right Click`** | Optical Aim / Zoom | Toggles scoped zoom / precision aim dot |
| **`Q` / `Wheel`** | Switch Weapon | Cycles Rifle (`Slot 1`), Plasma Repeater (`Slot 2`), Shotgun (`Slot 3`) |
| **`R`** | Reload | Triggers procedural viewmodel reload |
| **`E`** | Interact / Revive | Operates bulkhead doors, puzzle terminals, and holds to revive downed teammates (`+50 HP`) |
| **`F` / `H` / `M`** | Flashlight / Shader / Minimap | Toggle flashlight cone, toggle corridor dark shader, or expand `[M]` 2D tactical minimap |
| **`1 / 2 / 3`** | Quick Recovery | Use **Food Pack (`+20 HP`)**, **Bandage (`+30 HP`)**, or **Medkit (`+50 HP`)** |
| **`Esc`** | Pause / Skip Briefing | Suspends game in SP or skips `LevelBriefingOverlay` |

### Weapon Arsenal
| Weapon | Slot / Unlock | Damage | Mag / Reserve | Reload & Special Behavior |
|:-------|:--------------|:-------|:--------------|:--------------------------|
| **AK-47 Tactical Rifle (`Sniper`)** | Slot 1 (Default) | `100` Headshot / `40` Body | `5` (`10` Easy L3) / `20` | `2.0 s` 4-phase AK reload (`0.6 s` fire cooldown), optical zoom scope |
| **Plasma Repeater (`HeavyWeapon`)** | Slot 2 (`Tile 7` / L3) | `25` per bolt | `30` / `90` | `2.5 s` reload, rapid `0.15 s` automatic cadence |
| **Tactical Shotgun (`Shotgun`)** | Slot 3 (Level 2 unlock) | `220` Direct Blast | `1` / `6` (`+4`/box) | `1.6 s` break-action reload auto-triggered after every shot; 1-shots Sentinels (`200 HP`) |

---

## 5. Architectural Directory Layout

```text
FPSv11/qt project/
├── CMakeLists.txt                     # Qt 6.11.1 build configuration & QML module/resources
├── main.cpp                           # QGuiApplication setup, Quick3D surface & debug logging
├── README.md                          # Project overview, controls, run instructions
├── RunGame.bat / RunMultiplayer2Players.bat
├── assets/
│   ├── level_intro/                   # Pre-level briefing images (level 1/1..4.png, level 2.png, level 3.png)
│   ├── sounds/                        # Pooled WAV combat/SFX cues, ambient loops & prologue_final.flac
│   ├── textures/                      # 16x16 nearest-filtered architectural, enemy, pickup & survivor textures
│   └── CREDITS.txt                    # Asset attributions & CC0 details
├── vg_intro/                          # 5-panel opening prologue slides (vg1..vg5 .png/.jpg)
├── docs/                              # Architecture, flowcharts/UML, wireframes, algorithms & viva guides
├── qml/                               # Qt Quick 3D scene, HUD, overlays, 3D rigs & GLSL shaders
│   ├── Main.qml                       # Master View3D viewport, 60 FPS FrameAnimation loop, viewmodels & reloads
│   ├── LevelView.qml                  # Instanced map geometry, doors, relays, lasers & voxel pickups
│   ├── EnemyModel.qml                 # Articulated Drone & Sentinel 3D models + overhead HP bars
│   ├── SurvivorModel.qml              # Articulated remote co-op teammate rig & equipped weapon mount
│   ├── VentModel.qml / DoorModel.qml / AccessKeyModel.qml
│   ├── HUD.qml / Minimap.qml          # Tactical telemetry HUD & live expandable 2D grid minimap
│   ├── MainMenu.qml / PauseMenu.qml / GameOver.qml / StoryScreen.qml
│   ├── IntroSlideshow.qml / LevelBriefingOverlay.qml / MultiplayerLobby.qml
│   ├── CraneControlPanel.qml / CargoManifestPanel.qml / CircuitPuzzle.qml
│   ├── SecurityTerminal.qml / CoolantControlPanel.qml / AdminClueDialog.qml
│   └── dark_hallway.vert / dark_hallway.frag / dark_surface.frag
└── src/                               # C++17 simulation backend registered via QML_ELEMENT
    ├── GameConfig.h                   # Centralized physics, weapon, AI, timer & quality constants
    ├── GameManager.h/.cpp             # Application FSM, score, difficulty & 20:00 mission countdown
    ├── LevelData.h/.cpp               # 48x48 / 64x64 / 40x40 tile grids, spawns, keys, doors & reachability BFS
    ├── LevelManager.h/.cpp            # Runtime tile queries, flood-fill room awareness, doors, keys & relays
    ├── TileMapInstancing.h/.cpp       # QQuick3DInstancing transform & ±6% tint buffer builder
    ├── CollisionSystem.h/.cpp         # Sub-stepped X/Z axis-separated AABB wall-sliding
    ├── GameWorld.h/.cpp               # Gravity, height queries & hybrid 2D/3D DDA raycasting
    ├── Player.h/.cpp / HealthSystem.h/.cpp / Inventory.h/.cpp / Pickup.h/.cpp / AccessKeyPickup.h/.cpp
    ├── Weapon.h/.cpp / Sniper.h/.cpp / HeavyWeapon.h/.cpp / Shotgun.h/.cpp
    ├── Enemy.h/.cpp / EnemyManager.h/.cpp / Door.h/.cpp / PuzzleManager.h/.cpp
    ├── CoolingVent.h/.cpp / BossArena.h/.cpp
    ├── AnimationManager.h/.cpp / AudioManager.h/.cpp
    └── NetworkManager.h/.cpp          # UDP Port 45454 LAN discovery, world snapshots & Host-authoritative combat
```

---

## 6. LAN Co-op Multiplayer

* **UDP Discovery & Joining (`NetworkManager`)**: Hosts broadcast a 1 Hz discovery beacon on UDP port `45454` with a 4-digit lobby code; Clients join from `MultiplayerLobby.qml` by selecting a discovered lobby or entering a code / IP address (up to 4 players).
* **Host-Authoritative Simulation**:
  * **Host** executes player interactions (`Door`, `Pickup`, `PuzzleManager`, `Enemy` hits) directly, updates AI against a unified list of all living local/remote targets (`updateAllMultiplayer`), broadcasts `enemies_sync` at 20 Hz, sends `enemy_shoot` and targeted `player_damaged` events, and reconciles world state via 5 Hz `world_snapshot` packets.
  * **Clients** disable local-only enemy damage deduction and instead forward `enemy_hit`, `door_toggle`, and `pickup_taken` requests to the Host for authoritative resolution.
* **Downed & Revive Mechanic**: Reaching `0 HP` in multiplayer places a player in a 30-second **Downed** state; teammates can hold `[E]`/`[R]` nearby to revive them at `50 HP`.

---

## 7. Complete Documentation Suite

Refer to the markdown guides in [docs/](docs):
* [docs/ARCHITECTURE_AND_FILES.md](docs/ARCHITECTURE_AND_FILES.md) — File-by-file module breakdown and C++/QML topology.
* [docs/FLOWCHARTS_AND_UML.md](docs/FLOWCHARTS_AND_UML.md) — Campaign progression, `GameManager` FSM, and UML class diagram.
* [docs/TECHNICAL_EXPLANATIONS.md](docs/TECHNICAL_EXPLANATIONS.md) — Mathematical details on GPU instancing, DDA raycasting, AABB sliding, BFS room AI, shaders, reloads, and LAN sync.
* [docs/UI_WIREFRAMES.md](docs/UI_WIREFRAMES.md) — Wireframe layouts for Menu, HUD, Minimap, Briefing, Lobby, and Puzzle terminals.
* [docs/VIVA_PREPARATION_GUIDE.md](docs/VIVA_PREPARATION_GUIDE.md) — High-probability viva Q&A aligned strictly with the current codebase.
* [docs/PROJECT_SPEC_AND_FUTURE.md](docs/PROJECT_SPEC_AND_FUTURE.md) — Tech stack, Qt6 modules, and future enhancement roadmap.

---

## 8. License & Attribution

Developed for academic Computer Graphics Laboratory coursework at Jadavpur University.
* **Source Code**: MIT License.
* **Game Assets**: Original voxel textures, sounds, and briefing assets ([assets/CREDITS.txt](assets/CREDITS.txt)).
