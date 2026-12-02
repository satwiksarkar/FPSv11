# Project VANGUARD: Technical Specification & Future Roadmap

This document outlines the final technical specifications, Qt6/CMake modules, active subsystems, and future enhancement roadmap for **FPSLabGame — Project VANGUARD**.

---

## 1. Technical Stack & Environment

* **Target Operating System**: Microsoft Windows 10 / 11 (64-bit)
* **Application Framework**: Qt 6.11.1
* **C++ Standard**: ISO C++17 (`set(CMAKE_CXX_STANDARD 17)`)
* **Build System**: CMake 3.22+ with Ninja / MinGW Makefiles
* **Compiler**: MinGW-w64 13.1.0 (64-bit)
* **3D Engine & Shaders**: Qt Quick 3D (`QQuick3DInstancing`, custom GLSL post-processing shaders)
* **Audio Engine**: Qt Multimedia (`QSoundEffect` SFX pools + `MediaPlayer` FLAC prologue playback)
* **Networking**: Qt Network (`QUdpSocket` Host-authoritative LAN co-op on port `45454`)

---

## 2. Qt Modules & CMake Configuration

As configured in [CMakeLists.txt](../CMakeLists.txt):

```cmake
find_package(Qt6 REQUIRED COMPONENTS Quick Quick3D Multimedia Network)
```

* `Qt6::Quick`: Declarative QML UI, overlays, animations, and 2D minimap rendering.
* `Qt6::Quick3D`: 3D spatial scene graph, `PerspectiveCamera`, custom shader `Effect` pipeline, and `QQuick3DInstancing`.
* `Qt6::Multimedia`: Low-latency pooled `QSoundEffect` audio channels and `.flac` prologue soundtrack playback.
* `Qt6::Network`: UDP discovery beacons, lobby handshakes, 20 Hz enemy sync, and 5 Hz world state reconciliation.

---

## 3. Subsystem Architectural Mapping

| Subsystem Domain | Responsible Source Files | Functional Role |
|:-----------------|:-------------------------|:----------------|
| **Core Game State** | [src/GameManager.h/.cpp](../src/GameManager.h), [src/GameConfig.h](../src/GameConfig.h) | FSM transitions (`MainMenu`, `StoryText`, `Playing`, `Paused`, `GameOver`, `Won`), score, difficulty, 20:00 clock. |
| **Maps & Triggers** | [src/LevelData.h/.cpp](../src/LevelData.h), [src/LevelManager.h/.cpp](../src/LevelManager.h) | `48x48`, `64x64`, `40x40` maps, BFS reachability, `isInSameRoom()` flood-fill aggro, Power Relays, Access Keys. |
| **Puzzle Suite** | [src/PuzzleManager.h/.cpp](../src/PuzzleManager.h), [src/Door.h/.cpp](../src/Door.h) | Crane/Riddle, Power Routing + 200A Fuse, Security Terminal + Clues, Coolant Valves, 5-state anti-crush bulkhead doors. |
| **GPU Geometry & Shaders** | [src/TileMapInstancing.h/.cpp](../src/TileMapInstancing.h), [qml/dark_hallway.frag](../qml/dark_hallway.frag) | Contiguous `QQuick3DInstancing` buffers with ±6% tinting and clamped vignette/flashlight GLSL shader. |
| **Player & Physics** | [src/Player.h/.cpp](../src/Player.h), [src/CollisionSystem.h/.cpp](../src/CollisionSystem.h), [src/GameWorld.h/.cpp](../src/GameWorld.h) | Stand/Sprint/Crouch/Crawl kinematics, sub-stepped X/Z AABB sliding, hybrid DDA + obstacle raycasting. |
| **Health, Items & Keys** | [src/HealthSystem.h/.cpp](../src/HealthSystem.h), [src/Inventory.h/.cpp](../src/Inventory.h), [src/Pickup.h/.cpp](../src/Pickup.h), [src/AccessKeyPickup.h/.cpp](../src/AccessKeyPickup.h) | Clamped vitality, Food (`+20`), Bandages (`+30`), Medkits (`+50`), Ammo boxes, and `K1`–`K4` Access Keys. |
| **Weapon Arsenal** | [src/Weapon.h/.cpp](../src/Weapon.h), [src/Sniper.h/.cpp](../src/Sniper.h), [src/HeavyWeapon.h/.cpp](../src/HeavyWeapon.h), [src/Shotgun.h/.cpp](../src/Shotgun.h) | AK-47 Rifle (`100`/`40` DMG), Plasma Repeater (`25` DMG), Single-Shot Shotgun (`220` DMG) + procedural QML reloads. |
| **Enemy AI & Boss** | [src/Enemy.h/.cpp](../src/Enemy.h), [src/EnemyManager.h/.cpp](../src/EnemyManager.h), [src/BossArena.h/.cpp](../src/BossArena.h), [src/CoolingVent.h/.cpp](../src/CoolingVent.h) | 30-entity fixed pool, Drones (`40 HP`), Sentinels (`200 HP`), zero-alloc 2D BFS, 4 Level 3 Cooling Vents (`150 HP`). |
| **LAN Multiplayer** | [src/NetworkManager.h/.cpp](../src/NetworkManager.h), [qml/MultiplayerLobby.qml](../qml/MultiplayerLobby.qml), [qml/SurvivorModel.qml](../qml/SurvivorModel.qml) | 2–4 player LAN UDP sync, multi-target Host AI, `enemy_hit`/`player_damaged`, Downed/Revive recovery. |
| **UI, Minimap & Audio** | [qml/HUD.qml](../qml/HUD.qml), [qml/Minimap.qml](../qml/Minimap.qml), [qml/IntroSlideshow.qml](../qml/IntroSlideshow.qml), [qml/LevelBriefingOverlay.qml](../qml/LevelBriefingOverlay.qml), [src/AudioManager.h/.cpp](../src/AudioManager.h) | Live HUD telemetry, `[M]` expandable minimap, prologue & level briefing slideshows, pooled WAV + FLAC audio. |

---

## 4. Future Enhancement Roadmap (Marked as NOT Implemented)

1. **[NOT IMPLEMENTED] Real-Time Shadow Mapping (Cascaded Shadow Maps)**:
   Soft directional/spot shadows across instanced voxel walls and articulated enemies.
2. **[NOT IMPLEMENTED] UDP Delta Compression & Packet Sequencing**:
   Quantizing `enemies_sync` transforms into compact binary deltas for large co-op sessions.
3. **[NOT IMPLEMENTED] Destructible Voxel Cover Blocks**:
   Allowing high-damage Shotgun or Core blasts to shatter specific crate tiles dynamically.
4. **[NOT IMPLEMENTED] Persistent JSON Campaign Save Slots**:
   Saving sector progress, inventory, and score telemetry locally via `QStandardPaths::AppDataLocation`.
5. **[NOT IMPLEMENTED] Visual Level Matrix Editor**:
   In-engine QML grid painter exporting `LevelData` tile layouts, doors, keys, and spawn markers directly.
