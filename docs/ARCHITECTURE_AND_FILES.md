# Project VANGUARD: Architecture & File Breakdown

**Application**: FPSLabGame — Project VANGUARD  
**Framework**: Qt 6.11.1 (QtQuick, QtQuick3D, QtMultimedia, QtNetwork, C++17, CMake)

---

## 1. Directory Tree

```text
qt project/
├── CMakeLists.txt                     # Master CMake config (Quick, Quick3D, Multimedia, Network)
├── main.cpp                           # Entry point, Quick3D surface setup, run_debug.log handler
├── README.md                          # Primary overview, controls, arsenal, co-op & docs index
├── RunGame.bat / RunMultiplayer2Players.bat
├── assets/
│   ├── level_intro/                   # Pre-level briefing slides (level 1/1..4.png, level 2.png, level 3.png)
│   ├── sounds/                        # WAV SFX cues, ambient sector loops & prologue_final.flac
│   ├── textures/                      # 16x16 nearest-filtered architectural, enemy, item & survivor PNGs
│   └── CREDITS.txt                    # Asset provenance and licenses
├── vg_intro/                          # 5-panel opening prologue artwork (vg1..vg5 .png/.jpg)
├── docs/                              # Architecture, flowcharts/UML, technical specs, wireframes & viva
├── scripts/                           # Asset/texture generation helper Python scripts
├── qml/                               # Declarative QML UI, 3D rigs, puzzle dialogs & GLSL shaders
│   ├── Main.qml                       # Master View3D viewport, 60 FPS loop, viewmodels & reload rigs
│   ├── LevelView.qml                  # Instanced 3D voxel geometry, doors, power relays, lasers & pickups
│   ├── EnemyModel.qml                 # Procedural 3D Drone & Sentinel rigs + overhead health bars
│   ├── SurvivorModel.qml              # Articulated remote co-op player avatar + equipped weapon mount
│   ├── VentModel.qml / DoorModel.qml / AccessKeyModel.qml
│   ├── HUD.qml                        # Telemetry HUD, dynamic crosshair, sniper scope & key ledger
│   ├── Minimap.qml                    # Live grid 2D tactical radar with [M] expanded view
│   ├── IntroSlideshow.qml             # 5-panel opening prologue player with FLAC soundtrack sync
│   ├── LevelBriefingOverlay.qml       # Pre-level skippable 16:9 tactical schematic slideshow
│   ├── MultiplayerLobby.qml           # LAN co-op Host/Join lobby, 4-digit codes & IP connect
│   ├── MainMenu.qml / PauseMenu.qml / GameOver.qml / StoryScreen.qml
│   ├── CraneControlPanel.qml / CargoManifestPanel.qml / CircuitPuzzle.qml
│   ├── SecurityTerminal.qml / CoolantControlPanel.qml / AdminClueDialog.qml
│   └── dark_hallway.vert / dark_hallway.frag / dark_surface.frag
└── src/                               # C++17 backend subsystems exposed via QML_ELEMENT
    ├── GameConfig.h                   # Physics, weapons, enemy AI, mission clock & quality constants
    ├── GameManager.h/.cpp             # Lifecycle FSM, score, difficulty & 20:00 countdown timer
    ├── LevelData.h/.cpp               # Tile grids (48x48, 64x64, 40x40), doors, keys, spawns & BFS
    ├── LevelManager.h/.cpp            # Runtime grid loader, room flood-fill, doors, relays & triggers
    ├── TileMapInstancing.h/.cpp       # QQuick3DInstancing transform & ±6% tint buffer builder
    ├── CollisionSystem.h/.cpp         # Axis-separated sub-stepped AABB wall-sliding
    ├── GameWorld.h/.cpp               # Gravity, height queries & hybrid DDA raycasting
    ├── Player.h/.cpp                  # Locomotion (walk/sprint/crouch/crawl), mouse look & stances
    ├── HealthSystem.h/.cpp            # Clamped HP, damage events & vitality signals
    ├── Inventory.h/.cpp               # Food Packs (+20), Bandages (+30), Medkits (+50)
    ├── Pickup.h/.cpp / AccessKeyPickup.h/.cpp
    ├── Door.h/.cpp                    # 5-state sliding bulkhead door FSM & anti-crush checks
    ├── PuzzleManager.h/.cpp           # Level 1 puzzle suite (Crane/Riddle, Power, Security, Coolant, Clues)
    ├── Weapon.h/.cpp / Sniper.h/.cpp / HeavyWeapon.h/.cpp / Shotgun.h/.cpp
    ├── Enemy.h/.cpp / EnemyManager.h/.cpp
    ├── CoolingVent.h/.cpp / BossArena.h/.cpp
    ├── AnimationManager.h/.cpp        # Bullet tracers, sparks, explosion rings & damage flashes
    ├── AudioManager.h/.cpp            # Pooled QSoundEffect cues, sector loops & FLAC prologue playback
    └── NetworkManager.h/.cpp          # UDP port 45454 LAN discovery, snapshots & Host-authoritative sync
```

---

## 2. File-by-File Breakdown

### Build & Root Configuration
* [CMakeLists.txt](../CMakeLists.txt): Declares executable `FPSLabGame`, binds the QML module `FPSLabGame` via `qt_add_qml_module()`, registers C++ sources, QML components, shaders, textures, audio, and `level_intro` / `vg_intro` resources, and links `Qt6::Quick`, `Qt6::Quick3D`, `Qt6::Multimedia`, and `Qt6::Network`.
* [main.cpp](../main.cpp): Initializes `QGuiApplication`, applies `QQuick3D::idealSurfaceFormat()`, installs file logging to `run_debug.log`, and loads module `FPSLabGame` component `Main`.
* [src/GameConfig.h](../src/GameConfig.h): Central constants covering the 20-minute mission clock (`1200.0 s`), stance speeds (`300` walk, `450` sprint, `140` crouch, `85` crawl), eye heights (`160` / `90` / `45`), pitch limits (`[-80°, +80°]`), weapon stats, Drone (`40 HP`) and Sentinel (`200 HP`) balance, and `MAX_ACTIVE_ENEMIES = 30`.

### Core World, Level & Physics Subsystems (`src/`)
* [src/GameManager.h/.cpp](../src/GameManager.h): Coordinates `MainMenu`, `StoryText`, `Playing`, `Paused`, `GameOver`, and `Won`, difficulty settings, combat score, and the countdown mission timer.
* [src/LevelData.h/.cpp](../src/LevelData.h): Defines Level 1 (`48 × 48`), Level 2 (`64 × 64`), and Level 3 (`40 × 40`) matrices, `DoorDef`, `KeyDef`, `PickupItemDef`, multi-height floor/ceiling queries, and BFS spawn-to-exit reachability checks.
* [src/LevelManager.h/.cpp](../src/LevelManager.h): Loads sectors, resolves door locking/opening/anti-crush updates, manages Level 1 Access Keys (`K1`–`K4`), Overhead Power Relays & Laser Cage state, `isInSameRoom()` flood-fill ambush detection, and `hasOpenRouteTo()` checks.
* [src/TileMapInstancing.h/.cpp](../src/TileMapInstancing.h): Converts architectural layers into `QQuick3DInstancing` buffers with deterministic ±6% per-tile RGB color variation so thousands of blocks render in minimal GPU draw calls.
* [src/CollisionSystem.h/.cpp](../src/CollisionSystem.h): Performs axis-separated sub-stepped AABB resolution (X then Z) against solid tiles and blocking doors for smooth wall-sliding.
* [src/GameWorld.h/.cpp](../src/GameWorld.h): Handles world gravity, ground height queries, and hybrid DDA grid + obstacle bounding-box raycasting (`raycastDDA`).
* [src/Door.h/.cpp](../src/Door.h): Implements 5-state (`Locked`, `Closed`, `Opening`, `Open`, `Closing`) sliding bulkhead doors across `Standard`, `KeyLocked`, `AreaLocked`, and `MainExit` types.
* [src/PuzzleManager.h/.cpp](../src/PuzzleManager.h): Drives Level 1's four independent puzzles—Cargo Manifest / Crane Control, Power Circuit & 200A Ceramic Fuse, Security Terminal & Administration Clues, and Coolant Valve Regulation.

### Player, Combat & Arsenal (`src/`)
* [src/Player.h/.cpp](../src/Player.h): Kinematic movement (`Stand`, `Sprint`, `Crouch`, `Crawl`), clamped mouse look, jumping, crouched/crawl eye height smoothing, weapon selection, and healing item usage.
* [src/HealthSystem.h/.cpp](../src/HealthSystem.h): Clamps HP (`0..100` for player), triggers damage/heal notifications, and manages elimination states.
* [src/Inventory.h/.cpp](../src/Inventory.h) & [src/Pickup.h/.cpp](../src/Pickup.h) & [src/AccessKeyPickup.h/.cpp](../src/AccessKeyPickup.h): Tracks consumable recovery items (`Food +20`, `Bandage +30`, `Medkit +50`), ammo pickups, and Level 1 encrypted `K1`–`K4` keycards.
* [src/Weapon.h/.cpp](../src/Weapon.h): Base firearm lifecycle (`fire()`, reload timing, `commitReload()`, `cancelReload()`, ammo pools).
* [src/Sniper.h/.cpp](../src/Sniper.h): Slot 1 AK-47 Tactical Rifle (`100` headshot / `40` bodyshot, `0.6 s` cooldown, `2.0 s` reload, optical scope zoom).
* [src/HeavyWeapon.h/.cpp](../src/HeavyWeapon.h): Slot 2 Plasma Repeater (`25` damage, `0.15 s` rapid cooldown, `30`-round mag, `2.5 s` reload).
* [src/Shotgun.h/.cpp](../src/Shotgun.h): Slot 3 Single-Shot Tactical Shotgun (`220` direct blast, `1`-shell mag auto-reloading in `1.6 s`, `+4` shells per cartridge box).

### AI, Boss & Networking (`src/`)
* [src/Enemy.h/.cpp](../src/Enemy.h): Dual-archetype FSMs for Aerial **Drones** (`40 HP`, melee & shooter variants, `Idle -> Chase -> Attack -> Dead`) and Heavy **Sentinels** (`200 HP`, `Guard -> Detect -> Aim -> Shoot -> Search -> Dead`) with zero-alloc `computeBFSPath` navigation and multi-target LoS selection.
* [src/EnemyManager.h/.cpp](../src/EnemyManager.h): Pre-allocates a 30-enemy fixed object pool, runs `updateAll()` / `updateAllMultiplayer()`, tracks nearest target telemetry, and executes `alertEnemiesInSameRoom()`.
* [src/CoolingVent.h/.cpp](../src/CoolingVent.h) & [src/BossArena.h/.cpp](../src/BossArena.h): Coordinates Level 3's four `150 HP` Cooling Vents, core shield collapse, and `5.0 s` Drone wave spawning.
* [src/NetworkManager.h/.cpp](../src/NetworkManager.h): UDP port `45454` LAN discovery beacons (`1 Hz`), 4-digit lobby codes, per-frame player states, `20 Hz` `enemies_sync`, `5 Hz` `world_snapshot`, `enemy_hit`, `enemy_shoot`, `player_damaged`, and co-op `Downed`/`Revive` synchronization.

### Presentation, Shaders & Audio (`src/` & `qml/`)
* [src/AudioManager.h/.cpp](../src/AudioManager.h) & [src/AnimationManager.h/.cpp](../src/AnimationManager.h): Pooled `QSoundEffect` sound channels, ambient sector audio, prologue `.flac` playback, and 3D tracers/sparks/explosions.
* [qml/Main.qml](../qml/Main.qml): Master `View3D` scene, 60 FPS `FrameAnimation` loop, FPS camera, local procedural reload animations (4-phase AK-47 rock-in & Shotgun break-action barrel/shell ejection), and LAN packet handlers.
* [qml/LevelView.qml](../qml/LevelView.qml), [qml/DoorModel.qml](../qml/DoorModel.qml), [qml/EnemyModel.qml](../qml/EnemyModel.qml), [qml/SurvivorModel.qml](../qml/SurvivorModel.qml), [qml/VentModel.qml](../qml/VentModel.qml), [qml/AccessKeyModel.qml](../qml/AccessKeyModel.qml): 3D instanced map layers and articulated entity rigs (`SurvivorModel` aligned forward with `eulerRotation.y = 180.0 - root.yaw`).
* [qml/dark_hallway.vert](../qml/dark_hallway.vert), [qml/dark_hallway.frag](../qml/dark_hallway.frag), [qml/dark_surface.frag](../qml/dark_surface.frag): Custom post-processing GLSL shaders for corridor vignette and toggleable radial flashlight illumination.
* [qml/HUD.qml](../qml/HUD.qml), [qml/Minimap.qml](../qml/Minimap.qml), [qml/IntroSlideshow.qml](../qml/IntroSlideshow.qml), [qml/LevelBriefingOverlay.qml](../qml/LevelBriefingOverlay.qml), [qml/MultiplayerLobby.qml](../qml/MultiplayerLobby.qml), and Puzzle Overlays (`CraneControlPanel.qml`, `CargoManifestPanel.qml`, `CircuitPuzzle.qml`, `SecurityTerminal.qml`, `CoolantControlPanel.qml`, `AdminClueDialog.qml`): Reactive UI overlays and interactive level terminals.
