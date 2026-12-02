# Project VANGUARD: College Viva Examination Preparation Guide

This guide provides crisp viva examination questions and answers aligned strictly with the current **C++17** and **Qt Quick 3D / QML** codebase of **FPSLabGame — Project VANGUARD**.

---

### Q1: How do C++ simulation logic and QML UI communicate without blocking frames?
**Answer:**  
Using Qt's meta-object bindings (`Q_OBJECT`, `Q_PROPERTY`, `Q_INVOKABLE`, `QML_ELEMENT`):
* **C++ Backend**: Owns physics (`CollisionSystem`, `GameWorld`), weapons (`Sniper`, `HeavyWeapon`, `Shotgun`), AI (`EnemyManager`), puzzles (`PuzzleManager`), and UDP networking (`NetworkManager`).
* **QML Frontend**: Drives the `View3D` scene, procedural reload animations, HUD, 2D Minimap, and overlays inside `Main.qml`'s `FrameAnimation` loop while reacting automatically to C++ property notifications.

---

### Q2: How are thousands of 3D map cubes rendered smoothly at 60 FPS?
**Answer:**  
Via hardware GPU instancing in [src/TileMapInstancing.cpp](../src/TileMapInstancing.cpp) subclassing `QQuick3DInstancing`. Instead of creating thousands of separate QML `Model` nodes, each map layer packs all `QMatrix4x4` block transforms plus deterministic ±6% RGB tile tinting into one contiguous GPU instance table rendered with a single `#Cube` mesh call inside [qml/LevelView.qml](../qml/LevelView.qml).

---

### Q3: How does hitscan shooting detect walls, enemies, cooling vents, and relays?
**Answer:**  
In [src/GameWorld.cpp](../src/GameWorld.cpp), `GameWorld::raycastDDA()` performs a **Digital Differential Analysis (DDA)** grid traversal combined with obstacle bounding boxes to compute the nearest geometry distance $t_{\text{wall}}$. Weapon fire (`Sniper`, `HeavyWeapon`, `Shotgun`) tests active enemy Head/Body hitboxes, Level 3 Cooling Vents, and Level 1 overhead Power Relays along that same ray and resolves strictly the closest intersection before $t_{\text{wall}}$.

---

### Q4: How are wall corners prevented from snagging player movement?
**Answer:**  
`CollisionSystem::resolveMovement()` ([src/CollisionSystem.cpp](../src/CollisionSystem.cpp)) splits displacement into sub-steps (max `25.0 u` per step) and resolves **X-axis overlap separately from Z-axis overlap** against solid tiles and blocking doors. Because X and Z are independent, pressing diagonally against a wall yields smooth wall-sliding, while Crawling shrinks horizontal collision radius from `32.0 u` to `26.0 u` (`eyeHeight = 45.0 u`) for passing through low ducts.

---

### Q5: Compare the three weapons and explain the procedural reload rigs.
**Answer:**  
* **AK-47 Tactical Rifle (`Sniper`)**: `100` Headshot / `40` Body damage, `5` rounds (`10` in Easy L3), `2.0 s` 4-phase QML reload (cant rifle, rock-out mag, rock-in fresh mag, rack right-side charging handle).
* **Plasma Repeater (`HeavyWeapon`)**: `25` damage per bolt, `30`-round mag, `0.15 s` rapid cooldown, `2.5 s` reload.
* **Tactical Shotgun (`Shotgun`)**: `220` direct blast (one-shots `200 HP` Sentinels and `40 HP` Drones), `1`-shell capacity, `1.6 s` break-action barrel-hinge + shell-ejection reload triggered automatically after every shot, calling `commitReload()` on completion.

---

### Q6: How do Enemy AI states, BFS pathfinding, and Room-Wide Ambush work?
**Answer:**  
In [src/EnemyManager.cpp](../src/EnemyManager.cpp) and [src/Enemy.cpp](../src/Enemy.cpp):
* `EnemyManager` pre-allocates a fixed pool of `MAX_ACTIVE_ENEMIES = 30` entities (zero dynamic combat allocations).
* **Drones (`40 HP`)** use `Idle -> Chase -> Attack -> Dead`; **Sentinels (`200 HP`)** use `Guard -> Detect -> Aim (0.35s) -> Shoot -> Search -> Dead`.
* Enemies compute 2D grid paths via zero-allocation `computeBFSPath()` every `0.4 s`, treating closed bulkhead doors as blocked.
* `LevelManager::isInSameRoom()` flood-fills rooms up to closed doors so entering a room alerts all enemies inside, while `hasOpenRouteTo()` triggers aggro within 10 unobstructed blocks.

---

### Q7: How does the custom corridor shader keep dark areas atmospheric yet playable?
**Answer:**  
[qml/dark_hallway.frag](../qml/dark_hallway.frag) computes radial distance from screen center (`length(vCenterOffset)`) to apply a smooth vignette and an additive toggleable flashlight beam (`[F]`). Crucially, darkness attenuation is clamped to a **`0.65` minimum visibility floor** so walls and silhouettes always remain readable, with `[H]` toggling the shader on or off.

---

### Q8: How is Level 1 progression validated and organized?
**Answer:**  
[src/LevelData.cpp](../src/LevelData.cpp) runs BFS `checkReachability()` from `TileCode::PlayerSpawn` across walkable tiles (`48 × 48` Level 1, `64 × 64` Level 2, `40 × 40` Level 3) to confirm unobstructed routes. Inside Level 1, [src/PuzzleManager.cpp](../src/PuzzleManager.cpp) tracks four independent puzzles (Cargo Warehouse Crane/Riddle, Power Routing + 200A Fuse & Laser Cage Relays, Security Terminal + Admin Clues, Coolant Valves) granting Access Keys `K1`–`K4` for the Exit Elevator (`Tile 4`).

---

### Q9: How does camera pitch stay safe from gimbal inversion?
**Answer:**  
In [src/Player.cpp](../src/Player.cpp), vertical look angle is clamped strictly to `[-80°, +80°]` (`GameConfig::PITCH_LIMIT_MIN` / `PITCH_LIMIT_MAX`) while horizontal yaw rotates freely through 360°.

---

### Q10: How does LAN Co-op Multiplayer stay synchronized without Host/Client desyncs?
**Answer:**  
[src/NetworkManager.cpp](../src/NetworkManager.cpp) uses **Host-Authoritative UDP synchronization** on port `45454`:
* **Host** executes local interactions (doors, pickups, puzzles, hits) directly, evaluates AI against a unified target list of all living Host + remote players (`updateAllMultiplayer`), broadcasts `enemies_sync` at `20 Hz`, sends targeted `player_damaged` / `enemy_shoot` events, and sends `5 Hz` `world_snapshot` state reconciliation (never overwriting itself).
* **Clients** disable local enemy damage deduction, instead sending `enemy_hit`, `door_toggle`, and `pickup_taken` packets to the Host. Remote teammates render via [qml/SurvivorModel.qml](../qml/SurvivorModel.qml) with `eulerRotation.y: 180.0 - root.yaw` so facing matches camera direction.

---

### Q11: How does the Level 3 Boss fight work?
**Answer:**  
In [src/BossArena.cpp](../src/BossArena.cpp), the central Logic Core cannot be bypassed directly while four Cooling Vents (`150 HP` each) remain active around the radial `40 × 40` arena. Perimeter Drones reinforce every `5.0 s`. Destroying all four vents collapses core coolant integrity and opens extraction (`Tile 11`).

---

### Q12: How do audio and pre-level briefings avoid stuttering or interrupting gameplay?
**Answer:**  
[src/AudioManager.cpp](../src/AudioManager.cpp) pre-loads pooled `QSoundEffect` voices so gunfire, reloads, door slides, and explosions play without disk I/O latency, while `MediaPlayer` streams `prologue_final.flac`. Before Levels 1–3, [qml/LevelBriefingOverlay.qml](../qml/LevelBriefingOverlay.qml) presents skippable `PreserveAspectFit` schematics—pausing the clock and AI in solo play while keeping LAN packets live in multiplayer.
