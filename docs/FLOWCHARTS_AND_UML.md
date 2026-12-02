# Project VANGUARD: Flowcharts & UML Diagrams

This document illustrates the campaign progression, application finite state machine, LAN co-op authority loop, and unified C++ UML architecture for **FPSLabGame — Project VANGUARD**.

---

## 1. Narrative & 3-Sector Campaign Flowchart

```mermaid
flowchart TD
    Launch(["Launch Application"]) --> Menu["Main Menu (Solo or LAN Co-op)"]
    Menu -->|"Solo"| Intro["5-Panel Opening Prologue (vg1-vg5 + FLAC Audio)"]
    Menu -->|"LAN Co-op"| Lobby["Multiplayer Lobby (Host Code / Join IP)"]
    Intro --> Brief1["Level 1 Tactical Briefing (4 Slides)"]
    Lobby --> Brief1

    Brief1 -->|"SPACE / ESC"| L1["LEVEL 1: Fabrication Floors (48x48)"]
    subgraph Sector1["Sector 1 Objectives"]
        L1 --> P1["Solve Puzzles: Crane/Riddle, Relays/Laser Cage, Switchboard, Security"]
        P1 --> Keys["Collect Access Keys K1 - K4"]
        Keys --> Exit1["Enter 4-Digit Override at Exit Elevator (Tile 4)"]
    end

    Exit1 --> Brief2["Level 2 Tactical Briefing"]
    Brief2 --> L2["LEVEL 2: The Armory (64x64)"]
    subgraph Sector2["Sector 2 Objectives"]
        L2 --> Armory["Battle Heavy Sentinels (200 HP) & Patrol Drones (40 HP)"]
        Armory --> Loot2["Unlock Tactical Shotgun & Plasma Repeater (Tile 7)"]
        Loot2 --> Exit2["Survive Crossfire Ambush (Tile 8) -> Descent Shaft (Tile 6)"]
    end

    Exit2 --> Brief3["Level 3 Tactical Briefing"]
    Brief3 --> L3["LEVEL 3: Logic Core Arena (40x40)"]
    subgraph Sector3["Sector 3 Boss Fight"]
        L3 --> Waves["Perimeter Drone Reinforcements (Every 5.0 s)"]
        Waves --> Vents["Destroy 4 Corner Cooling Vents (150 HP each)"]
        Vents --> Core["Core Shield Collapses -> Extract (Tile 11)"]
    end

    Core --> Win(["Victory Screen & Final Score"])
    L1 -->|"HP == 0 or 20:00 Clock Expires"| Over(["Game Over Screen"])
    L2 -->|"HP == 0 or 20:00 Clock Expires"| Over
    L3 -->|"HP == 0 or 20:00 Clock Expires"| Over
```

---

## 2. Game Lifecycle State Machine (`GameManager`)

```mermaid
stateDiagram-v2
    [*] --> MainMenu
    MainMenu --> StoryText : startGame() / Prologue
    StoryText --> Playing : continueFromStory()

    Playing --> Paused : pauseGame() [Esc]
    Paused --> Playing : resumeGame() [Esc / Resume]

    Playing --> Playing : LevelBriefingOverlay (Pauses SP Clock)
    Playing --> StoryText : advanceToNextLevel()
    Playing --> GameOver : triggerGameOver() [All Dead or Clock = 0]
    Playing --> Won : triggerWin() [Level 3 Core Cleared]

    GameOver --> Playing : restartGame()
    GameOver --> MainMenu : returnToMainMenu()
    Won --> Playing : restartGame()
    Won --> MainMenu : returnToMainMenu()
    Paused --> MainMenu : returnToMainMenu()
    Paused --> Playing : restartGame()
```

---

## 3. Unified C++ Architecture Class Diagram

```mermaid
classDiagram
    class GameManager {
        -GameState m_gameState
        -int m_score
        -Difficulty m_difficulty
        -float m_missionTimeRemaining
        +startGame() void
        +pauseGame() void
        +resumeGame() void
        +triggerGameOver() void
        +triggerWin() void
        +addScore(int points) void
    }

    class LevelData {
        +LEVEL1_SIZE: int = 48
        +LEVEL2_SIZE: int = 64
        +LEVEL3_SIZE: int = 40
        +getTile(level, row, col) int
        +getFloorHeight(level, row, col) float
        +getCeilingHeight(level, row, col) float
        +checkReachability(level, log) bool
    }

    class LevelManager {
        -int m_currentLevel
        -int m_collectedKeyMask
        +loadLevel(levelIndex) bool
        +isInSameRoom(posA, posB) bool
        +hasOpenRouteTo(posA, posB, maxBlocks) bool
        +damagePowerRelay(id, dmg) void
        +setDoorOpenRemote(id, open) void
    }

    class TileMapInstancing {
        -QByteArray m_instanceData
        -int m_instanceCount
        +buildInstances(...) void
    }

    class Door {
        -DoorType m_doorType
        -DoorState m_doorState
        -float m_openProgress
        +tryOpen(byPass) bool
        +update(dt, blockerNear) void
    }

    class PuzzleManager {
        -bool m_craneSolved
        -bool m_powerSolved
        -bool m_securitySolved
        -bool m_coolantSolved
        +solvedCount() int
    }

    class Player {
        -QVector3D m_position
        -float m_yaw
        -float m_pitch
        -bool m_isSprinting
        -bool m_isCrouching
        -bool m_isCrawling
        +switchWeapon() void
        +takeDamage(amount) void
        +heal(amount) void
    }

    class CollisionSystem {
        +resolveMovement(pos, delta, radius, eyeH) QVector3D
        +resolveAxisX(...) void
        +resolveAxisZ(...) void
    }

    class GameWorld {
        +raycastDDA(origin, dir, outDist, outNormal) bool
        +applyGravity(...) void
    }

    class Weapon {
        <<abstract>>
        #int m_ammo
        #int m_reserveAmmo
        #bool m_isReloading
        +fire() bool
        +commitReload() void
        +cancelReload() void
    }

    class Sniper {
        +shootAll(origin, dir, ...) HitType
    }

    class HeavyWeapon {
        +shootAll(origin, dir, ...) HitType
    }

    class Shotgun {
        +shootAll(origin, dir, ...) HitType
    }

    class Enemy {
        -EnemyType m_type
        -EnemyState m_state
        -bool m_hasAggro
        +update(...) void
        +takeDamage(amount, isHeadshot) void
    }

    class EnemyManager {
        -QList~Enemy*~ m_enemies
        +updateAll(...) void
        +updateAllMultiplayer(...) void
        +alertEnemiesInSameRoom(pos) void
        +checkRayHitAll(...) Enemy*
    }

    class BossArena {
        -QList~CoolingVent*~ m_vents
        +activeVentsCount() int
        +damageVent(index, amount) void
    }

    class CoolingVent {
        -int m_health
        +takeDamage(amount) void
    }

    class NetworkManager {
        -bool m_isHost
        -QString m_lobbyCode
        +hostLobby() void
        +joinLobby(codeOrIp) void
        +broadcastEnemiesSync(array) void
        +broadcastWorldSnapshot(obj) void
        +sendEnemyHit(idx, dmg, hs) void
        +sendPlayerDamaged(id, dmg, x, z) void
    }

    GameManager --> LevelManager : orchestrates
    LevelManager --> LevelData : queries
    LevelManager --> TileMapInstancing : builds
    LevelManager o-- Door : manages
    LevelManager ..> PuzzleManager : unlocks keys
    Player --> CollisionSystem : resolves wall-sliding
    Player --> GameWorld : physics & rays
    Player ..> Weapon : equips
    Weapon <|-- Sniper : inherits
    Weapon <|-- HeavyWeapon : inherits
    Weapon <|-- Shotgun : inherits
    EnemyManager o-- Enemy : pools (30 max)
    Enemy ..> GameWorld : DDA LoS
    BossArena o-- CoolingVent : manages 4 vents
    BossArena --> EnemyManager : spawns Drone waves
    EnemyManager <--> NetworkManager : Host sync & enemy hits
```
