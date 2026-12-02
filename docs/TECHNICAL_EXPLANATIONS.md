# Project VANGUARD: Technical Architecture & Core Algorithms

This document details the algorithms, mathematical foundations, rendering shaders, AI state machines, and multiplayer architecture implemented in **FPSLabGame — Project VANGUARD**.

---

## 1. 2D Tile Grids & Symbolic Tile Encodings

Levels 1–3 are defined by discrete 2D integer matrices in [src/LevelData.h](../src/LevelData.h) and [src/LevelData.cpp](../src/LevelData.cpp). Each grid cell spans `BLOCK_SIZE = 100.0` world units horizontally and stacks vertically using per-tile floor and ceiling heights (`getFloorHeight`, `getCeilingHeight`) for ducts, catwalks, and industrial bays:

```cpp
namespace TileCode {
    constexpr int Empty = 0;              // Walkable floor
    constexpr int Wall = 1;               // Solid reinforced wall (height: 300 u)
    constexpr int Crate = 2;              // Shipping crate obstacle (height: 200 u)
    constexpr int PlayerSpawn = 3;        // Initial spawn tile
    constexpr int Level1Exit = 4;         // Level 1 extraction elevator
    constexpr int AmmoPickup = 5;         // Ammunition resupply tile
    constexpr int Level2Exit = 6;         // Level 2 descent shaft
    constexpr int HeavyWeaponPickup = 7;  // Plasma Repeater unlock (Level 2)
    constexpr int TriggerTrap = 8;        // Crossfire ambush trigger (Level 2)
    constexpr int CoreWall = 9;           // VANGUARD armored mainframe blocks (Level 3)
    constexpr int Door = 10;              // Interactive 5-state sliding bulkhead door
    constexpr int Level3Exit = 11;        // Level 3 extraction pad
    constexpr int DoorPocket = 12;        // Solid sliding door housing
}
```

* **Level 1 (`48 × 48`) — Fabrication Floors**: Multi-room complex featuring the Cargo Warehouse, Shooting Gallery (`Laser Cage` + overhead Power Relays), Electrical Switchboard, Security Terminal, Administration Clues, and 4 encrypted Access Keys (`K1`–`K4`).
* **Level 2 (`64 × 64`) — The Armory**: Large corridor fortress housing Sentinels, Patrol Drones, **The Cache (`Tile 7`)**, unlockable **Shotgun**, and the **Crossfire Ambush (`Tile 8`)**.
* **Level 3 (`40 × 40`) — Logic Core Arena**: Radial boss chamber housing the shielded Logic Core surrounded by four destructible `150 HP` Cooling Vents and extraction pad (`Tile 11`).

---

## 2. GPU Hardware Instancing (`TileMapInstancing`)

Rendering thousands of standalone `#Cube` QML nodes would saturate scene-graph CPU overhead. Instead, [src/TileMapInstancing.cpp](../src/TileMapInstancing.cpp) subclasses `QQuick3DInstancing` to pack static architectural layers (walls, stone blocks, crates, floor plates, ceilings, exit pads, and ammo crates) into contiguous GPU buffers:

1. Each cell maps to world center:
   $$\vec{P} = \left((\text{col} + 0.5) \cdot S,\; y_{\text{center}},\; (\text{row} + 0.5) \cdot S\right), \quad S = 100.0$$
2. Each block computes a `QMatrix4x4` transform and deterministic integer-hash ±6% RGB per-tile color tinting, avoiding flat tiled repetition while batching an entire structural layer into a single GPU instanced draw pass inside [qml/LevelView.qml](../qml/LevelView.qml).

---

## 3. Custom Corridor Vignette & Flashlight GLSL Shaders

To establish dark sci-fi atmosphere without sacrificing combat readability, `SceneEnvironment` attaches [qml/dark_hallway.vert](../qml/dark_hallway.vert) and [qml/dark_hallway.frag](../qml/dark_hallway.frag):

* Using screen-center offset $\vec{d} = \text{vCenterOffset}$, the fragment shader darkens peripheral vision smoothly with radial distance.
* Toggling `[F]` injects an additive smooth radial beam (`uFlashlightOn`) centered on the aim reticle.
* Darkness attenuation is clamped (`clamp(..., 0.65, 1.0)`) so distant hallways remain moody without ever clipping to unplayable pitch black; `[H]` lets operators toggle the shader live.

---

## 4. Player Kinematics & Sub-Stepped AABB Wall-Sliding

Player motion in [src/Player.cpp](../src/Player.cpp) updates planar basis vectors from camera yaw ($\theta$), clamping pitch strictly to $[-80^\circ, +80^\circ]$:

$$\vec{F}_{\text{forward}} = \begin{pmatrix} \sin\theta \\ 0 \\ -\cos\theta \end{pmatrix}, \quad \vec{F}_{\text{right}} = \begin{pmatrix} \cos\theta \\ 0 \\ \sin\theta \end{pmatrix}$$

| Stance | Move Speed (`u/s`) | Eye Height (`u`) | Horizontal Radius (`u`) |
|:-------|:-------------------|:-----------------|:------------------------|
| **Standing** | `300.0` | `160.0` | `32.0` |
| **Sprinting (`Shift`)** | `450.0` | `160.0` | `32.0` |
| **Crouching (`C`)** | `140.0` | `90.0` | `32.0` |
| **Crawling (`Ctrl / Z`)** | `85.0` | `45.0` | `26.0` (low ducts) |

Frame displacement passes through `CollisionSystem::resolveMovement()` ([src/CollisionSystem.cpp](../src/CollisionSystem.cpp)), subdividing displacements above `25.0 u` and resolving **X-axis** overlap prior to **Z-axis** overlap against solid tiles and blocking `Door` bounds—delivering smooth corner-free wall sliding.

---

## 5. Ballistics, DDA Raycasting & Procedural Weapon Rigs

All three weapons (**AK-47 Tactical Rifle**, **Plasma Repeater**, and **Shotgun**) inherit shared ammo/cooldown/commit-reload lifecycles from [src/Weapon.cpp](../src/Weapon.cpp) and trace shots via `GameWorld::raycastDDA()` ([src/GameWorld.cpp](../src/GameWorld.cpp)):

1. Compute DDA step signs (`stepX`, `stepZ`), initial cell-boundary `tMax`, and axis stride `tDelta`.
2. Step across grid cells and test obstacle bounding boxes to locate the nearest geometry hit distance $t_{\text{wall}}$.
3. In parallel, evaluate enemy Head/Body capsules/AABBs, Level 3 Cooling Vents, and Level 1 overhead Power Relays (`damagePowerRelay`), resolving strictly the closest intersection before $t_{\text{wall}}$.

| Weapon | Damage | Mag / Reserve | Fire Cooldown | Procedural QML Reload Animation ([qml/Main.qml](../qml/Main.qml)) |
|:-------|:-------|:--------------|:--------------|:------------------------------------------------------------------|
| **AK-47 Rifle (`Sniper`)** | `100` HS / `40` Body | `5` (`10` Easy L3) / `20` | `0.60 s` | `2.0 s` 4-phase: cant rifle, rock-out mag, rock-in fresh mag, rack right-side charging handle |
| **Plasma Repeater (`HeavyWeapon`)** | `25` per bolt | `30` / `90` | `0.15 s` | `2.5 s` battery swap |
| **Tactical Shotgun (`Shotgun`)** | `220` Blast | `1` / `6` (`+4`/box) | `0.50 s` | `1.6 s` auto break-action: hinge barrel `-38°`, eject shell arc, slide fresh cartridge, snap shut |

---

## 6. Dual-Archetype Enemy AI, BFS Navigation & Room Flood-Fill

[src/EnemyManager.cpp](../src/EnemyManager.cpp) pre-allocates `MAX_ACTIVE_ENEMIES = 30` pooled entities with zero runtime heap churn. Both archetypes recompute 2D grid Breadth-First Search paths (`computeBFSPath`) every `0.4 s` (never per-frame), treating walls and closed bulkhead doors as blocked:

```mermaid
stateDiagram-v2
    state "Aerial Drone (40 HP)" as D {
        [*] --> Idle
        Idle --> Chase : Room Alert / 10-Tile Open Route / LoS
        Chase --> Attack : Range <= 140u (Melee) or 2500u (Shooter)
        Attack --> Chase : Target Moves
        Chase --> Dead : HP <= 0
        Attack --> Dead : HP <= 0
    }
    state "Heavy Sentinel (200 HP)" as S {
        [*] --> Guard
        Guard --> Detect : 3500u LoS / Room Alert
        Detect --> Aim : 0.35s Lock-On
        Aim --> Shoot : 2.0s Blaster Fire (15 DMG, 60% Acc)
        Shoot --> Search : Target Breaks LoS
        Search --> Dead : HP <= 0
    }
```

* **Room-Wide Ambush & 10-Block Open-Route Awareness**: `LevelManager::isInSameRoom()` flood-fills rooms stopping at closed door tiles so entering any occupied sector immediately alerts defenders inside, while `hasOpenRouteTo()` triggers chase within a 10-block unobstructed radius.

---

## 7. Level 1 Puzzles & Level 3 Boss Mechanics

* **Level 1 Puzzles ([src/PuzzleManager.cpp](../src/PuzzleManager.cpp))**:
  1. **Cargo Warehouse**: Container Crane balancing (`CraneControlPanel.qml`) + Cargo Manifest Riddle (`CargoManifestPanel.qml`) unlocking Key 1.
  2. **Research Wing / Shooting Gallery**: Circuit routing (`CircuitPuzzle.qml`) + `200A Ceramic Fuse` + shootable overhead **Power Relays** disabling the **Laser Cage** guarding Key 2.
  3. **Administration Security**: 3 investigation memos (`AdminClueDialog.qml`) + Keypad (`SecurityTerminal.qml`) unlocking Key 3.
  4. **Utilities Wing**: Dual-constraint valve tuning (`CoolantControlPanel.qml`) unlocking Key 4 and Exit Override entry.
* **Level 3 Boss Arena ([src/BossArena.cpp](../src/BossArena.cpp))**: Destroying all four `150 HP` Cooling Vents collapses core integrity while Drone reinforcements spawn every `5.0 s`, opening extraction (`Tile 11`).

---

## 8. Host-Authoritative LAN Co-op Multiplayer (`NetworkManager`)

[src/NetworkManager.cpp](../src/NetworkManager.cpp) coordinates 2–4 player sessions over UDP port `45454`:

* **Discovery & Handshake**: Host broadcasts a `1 Hz` LAN beacon with a 4-digit lobby code; Clients join via code or direct IP (e.g., `127.0.0.1`).
* **Authoritative Sync Rules**:
  * **Host** executes doors, pickups, puzzles, and enemy hits immediately, evaluates enemy AI against all living local and remote players (`updateAllMultiplayer`), broadcasts `enemies_sync` at `20 Hz`, sends targeted `player_damaged` / `enemy_shoot` packets, and reconciles world state via `5 Hz` `world_snapshot` packets (never applying snapshots onto itself).
  * **Clients** disable local enemy kills and forward `enemy_hit`, `door_toggle`, `pickup_taken`, and `world_event` requests to the Host.
  * **Avatar Alignment**: [qml/SurvivorModel.qml](../qml/SurvivorModel.qml) applies `eulerRotation.y: 180.0 - root.yaw` so remote models aim and walk in true camera alignment.
