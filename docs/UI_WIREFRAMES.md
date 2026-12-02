# Project VANGUARD: UI Wireframe Layouts

This document presents clean ASCII wireframes for the primary 2D overlays, HUD views, minimap, multiplayer lobby, and puzzle interfaces in **FPSLabGame — Project VANGUARD**.

---

## 1. Main Menu (`MainMenu.qml`)

```text
+==============================================================================+
|       [ PROJECT VANGUARD : TACTICAL INFILTRATION & RECLAMATION COMPLEX ]     |
|                                                                              |
|                     +-----------------------------------+                    |
|                     |       [ > DEPLOY SOLO MISSION ]   |                    |
|                     +-----------------------------------+                    |
|                     |       [ LAN CO-OP MULTIPLAYER ]   |                    |
|                     +-----------------------------------+                    |
|                     |     DIFFICULTY : [ EASY / HARD ]  |                    |
|                     +-----------------------------------+                    |
|                     |        [ SELECT SECTOR 1-3 ]      |                    |
|                     +-----------------------------------+                    |
|                     |      [ CONTROLS & OPERATOR LOG ]  |                    |
|                     +-----------------------------------+                    |
|                     |            [ EXIT GAME ]          |                    |
|                     +-----------------------------------+                    |
+==============================================================================+
```

---

## 2. Opening Prologue & Pre-Level Briefings (`IntroSlideshow.qml` & `LevelBriefingOverlay.qml`)

```text
+==============================================================================+
| #000000 Letterboxed 16:9 Canvas (Image.PreserveAspectFit)                    |
|                                               [ SLIDE 1 / 4  |  SPACE NEXT ] |
|                                               [              |   ESC SKIP  ] |
|                                                                              |
|                     [ TACTICAL SECTOR SCHEMATIC IMAGE ]                      |
|                     (Level 1 Slides 1-4 / Level 2 / Level 3)                 |
|                                                                              |
|   BOTTOM BRIEFING CAPTION: Clear objectives, sector callouts & key targets   |
+==============================================================================+
```

---

## 3. In-Game Head-Up Display (`HUD.qml`) & Expanded Minimap (`Minimap.qml`)

### A. Active Combat HUD
```text
+==============================================================================+
| [PLAYER: STAND 100/100 HP]   [SECTOR I // EASY]   [CLOCK 19:42]   +--------+ |
| [KEYS: K1  K2  K3  K4 0/4]                                        |MINIMAP | |
|                                                                   |[M EXP] | |
|                                                                   +--------+ |
|                                     |                             [F] LIGHT  |
|                                  -- + --                          [H] SHADER |
|                                     |                             SCORE: 450 |
|                                                                   HOSTILES:14|
|  (E) PRESS E TO OPEN DOOR / ACCESS TERMINAL                       SENTINEL HP|
|                                                                              |
| [1] FOOD x2  [2] BANDAGE x2  [3] MEDKIT x1             AK-47 SNIPER  5 / 20  |
+==============================================================================+
```

### B. Expanded 2D Tactical Minimap (`[M]` Key)
```text
+==============================================================================+
|                     === TACTICAL SECTOR GRID MAP [M] ===                     |
|  +------------------------------------------------------------------------+  |
|  |  #### Walls     == Sliding Doors     [*] K1-K4 Keys     [+] Medkits    |  |
|  |  ^ Player Dir   (o) Patrol Enemies   [E] Exit Lift                     |  |
|  |                                                                        |  |
|  |        #########===#########           [K1] CARGO BAY                  |  |
|  |        #   ^   |       o   #                                           |  |
|  |        #   +   ====        #########===#########                       |  |
|  |        #       |   [K2] LASER CAGE  |   [E]    #                       |  |
|  +------------------------------------------------------------------------+  |
|                          [ PRESS M TO COLLAPSE ]                             |
+==============================================================================+
```

---

## 4. LAN Co-op Lobby (`MultiplayerLobby.qml`)

```text
+==============================================================================+
|                        === LAN CO-OP SQUAD LOBBY ===                         |
|  +---------------------------------+  +-----------------------------------+  |
|  | HOST SQUAD                      |  | JOIN SQUAD                        |  |
|  | Lobby Code : [ 4829 ] (1 Hz UDP)|  | Enter 4-Digit Code or Host IP:    |  |
|  | Local IP   : 192.168.1.14       |  | [ 127.0.0.1                 ]     |  |
|  | Players (2/4):                  |  | Discovered LAN Lobbies:           |  |
|  |  * P1 Host  (Cyan)              |  |  > [4829] 192.168.1.14 (1/4)      |  |
|  |  * P2 Peer  (Orange)            |  |                                   |  |
|  | [ START MISSION (L1/L2/L3) ]    |  | [ REFRESH ]     [ JOIN LOBBY ]    |  |
|  +---------------------------------+  +-----------------------------------+  |
+==============================================================================+
```

---

## 5. Level 1 Interactive Puzzle Overlays

```text
+--------------------------------------+  +------------------------------------+
| CRANE & CARGO MANIFEST (Key 1)       |  | POWER CIRCUIT ROUTING (Key 2)      |
|  [Bay A] [Bay B] [Bay C]             |  |  Rotate Elbow / Tee Bus Nodes to   |
|  Move Color Containers + Answer      |  |  energize 200A Fuse -> Drop Laser  |
|  Manifest Weights to Unlock Vault    |  |  Cage after destroying Power Relays|
+--------------------------------------+  +------------------------------------+

+--------------------------------------+  +------------------------------------+
| SECURITY CODE TERMINAL (Key 3)       |  | COOLANT REGULATION PANEL (Key 4)   |
|  Keypad [0-9] + Admin Clue Memos     |  |  Tune Valve 1 / Valve 2 / Valve 3  |
|  Enter facility code to disarm lock  |  |  until Flow & Pressure hit green   |
+--------------------------------------+  +------------------------------------+
```

---

## 6. Pause Menu (`PauseMenu.qml`) & Mission Outcome (`GameOver.qml`)

```text
+==============================================================================+
|        === SIMULATION SUSPENDED ===     |      === MISSION SUMMARY ===       |
|                                         |                                    |
|        [ RESUME MISSION ]               |      STATUS : CORE NEUTRALIZED     |
|        [ RESTART CURRENT SECTOR ]       |      SCORE  : 4,850 PTS            |
|        [ SWITCH SECTOR (1 / 2 / 3) ]    |                                    |
|        [ RETURN TO MAIN MENU ]          |      [ PLAY AGAIN ]  [ MAIN MENU ] |
+==============================================================================+
```
