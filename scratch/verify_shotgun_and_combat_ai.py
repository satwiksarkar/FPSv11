"""
VANGUARD Automated Verification:
Combat AI, Sentinel Health Rebalance, and Level 2 Tactical Shotgun
"""
import os
import re

def verify_all():
    print("=== STARTING VANGUARD VERIFICATION ===")
    all_passed = True

    def check(condition, message):
        nonlocal all_passed
        if condition:
            print(f" [PASS] {message}")
        else:
            print(f" [FAIL] {message}")
            all_passed = False

    # 1. GameConfig.h
    with open("src/GameConfig.h", "r", encoding="utf-8") as f:
        cfg = f.read()
    check("SENTINEL_HEALTH = 200;" in cfg, "Sentinel Health set to 200 (2x Rifle Headshot Damage)")
    check("DRONE_HEALTH = 40;" in cfg, "Drone Health kept strictly unchanged at 40")
    check("SENTINEL_RANGE_TILES = 35.0f;" in cfg or "SENTINEL_RANGE_TILES = 30.0f;" in cfg or "SENTINEL_RANGE_TILES = 35" in cfg, "Sentinel range tiles expanded")
    check("SENTINEL_ATTACK_RADIUS = 3500.0f;" in cfg, "Sentinel attack radius expanded to 3500")
    check("DRONE_DETECT_RANGE = 3500.0f;" in cfg, "Drone detect range expanded to 3500")
    check("DRONE_SHOOT_RANGE = 2500.0f;" in cfg, "Drone shoot range expanded to 2500")
    check("SHOTGUN_DAMAGE = 220;" in cfg, "Shotgun damage set to 220 (1-shots Sentinel 200 HP and Drone 40 HP)")
    check("SHOTGUN_MAGAZINE_SIZE = 1;" in cfg, "Shotgun magazine size set to 1 shell")
    check("SHOTGUN_RESERVE_AMMO = 6;" in cfg, "Shotgun default reserve set to 6 shells")
    check("SHOTGUN_RELOAD_TIME = 1.6f;" in cfg, "Shotgun single-shot reload time set to 1.6s")
    check("AMMO_PICKUP_SHOTGUN = 4;" in cfg, "Shotgun ammo pickup gives +4 shells")

    # 2. Enemy.h & Enemy.cpp
    with open("src/Enemy.h", "r", encoding="utf-8") as f:
        enemy_h = f.read()
    with open("src/Enemy.cpp", "r", encoding="utf-8") as f:
        enemy_cpp = f.read()
    check("isEngaged" in enemy_h and "hasAggro" in enemy_h, "Enemy has isEngaged/hasAggro property & methods")
    check("m_hasAggro = true" in enemy_cpp, "Taking damage immediately triggers aggressive state (hasAggro=true)")
    check("hasLineOfSight" in enemy_cpp and "raycastDDA" in enemy_cpp, "Line of sight check implemented with raycastDDA for Sentinel & Drone engagement")
    check("m_hasAggro" in enemy_cpp and ("if (m_hasAggro)" in enemy_cpp or "if (m_hasAggro &&" in enemy_cpp or "if (m_hasAggro ||" in enemy_cpp), "Persistent aggro loop preserves combat state without disengaging on distance")

    # 3. Shotgun.h & Shotgun.cpp
    with open("src/Shotgun.h", "r", encoding="utf-8") as f:
        shotgun_h = f.read()
    with open("src/Shotgun.cpp", "r", encoding="utf-8") as f:
        shotgun_cpp = f.read()
    with open("src/Weapon.cpp", "r", encoding="utf-8") as f:
        weapon_cpp = f.read()
    check("class Shotgun : public Weapon" in shotgun_h, "Shotgun inherits from Weapon base class")
    check("QML_ELEMENT" in shotgun_h, "Shotgun is registered as QML_ELEMENT")
    check("m_ammo == 0 && m_reserveAmmo > 0" in weapon_cpp and "reload();" in weapon_cpp, "Single-shot automatic reload logic implemented in Weapon::fire")
    check("SHOTGUN_DAMAGE" in shotgun_cpp, "Shotgun deals SHOTGUN_DAMAGE (220 HP)")

    # 4. Player.h & Player.cpp
    with open("src/Player.h", "r", encoding="utf-8") as f:
        player_h = f.read()
    with open("src/Player.cpp", "r", encoding="utf-8") as f:
        player_cpp = f.read()
    check("hasShotgun" in player_h and "giveShotgun" in player_h, "Player tracks hasShotgun ownership")
    check("void Player::switchWeapon()" in player_cpp and "m_hasShotgun" in player_cpp, "switchWeapon cycles across 0 (Sniper), 1 (Plasma), 2 (Shotgun)")

    # 5. LevelData.h & LevelData.cpp
    with open("src/LevelData.h", "r", encoding="utf-8") as f:
        lvl_h = f.read()
    with open("src/LevelData.cpp", "r", encoding="utf-8") as f:
        lvl_cpp = f.read()
    check("getLevel2ShotgunSpawn" in lvl_h and "getLevel2ShotgunAmmoSpawns" in lvl_h, "Level 2 Shotgun and ammo spawn declarations present")
    check("(46.0f + 0.5f) * bs" in lvl_cpp and "(4.0f + 0.5f) * bs" in lvl_cpp, "Level 2 Shotgun placed in open corridor at (450, 25, 4650)")

    # 6. LevelManager.h & LevelManager.cpp
    with open("src/LevelManager.h", "r", encoding="utf-8") as f:
        lm_h = f.read()
    with open("src/LevelManager.cpp", "r", encoding="utf-8") as f:
        lm_cpp = f.read()
    check("consumeShotgunTile" in lm_h and "consumeShotgunAmmoTile" in lm_h, "LevelManager has Shotgun pickup consumption methods")
    check("m_shotgunCollected" in lm_cpp, "LevelManager tracks shotgun collection state")

    # 7. LevelView.qml
    with open("qml/LevelView.qml", "r", encoding="utf-8") as f:
        lv_qml = f.read()
    check("shotgunPickup" in lv_qml or "level2Shotgun" in lv_qml or "4650" in lv_qml, "LevelView renders 3D Shotgun pickup in Level 2")
    check("shotgunAmmoBoxes" in lv_qml, "LevelView renders scattered Shotgun Cartridge boxes")

    # 8. HUD.qml
    with open("qml/HUD.qml", "r", encoding="utf-8") as f:
        hud_qml = f.read()
    check("hasShotgun" in hud_qml, "HUD has hasShotgun property")
    check("shotgunAmmo" in hud_qml and "shotgunReserve" in hud_qml, "HUD tracks shotgunAmmo and shotgunReserve")
    check("#ff5722" in hud_qml, "HUD weapon frame styles Shotgun with tactical orange theme")

    # 9. SurvivorModel.qml
    with open("qml/SurvivorModel.qml", "r", encoding="utf-8") as f:
        survivor_qml = f.read()
    check("root.currentWeaponIndex === 2" in survivor_qml, "SurvivorModel renders distinct 3D Shotgun model for weaponIndex 2")

    # 10. Main.qml
    with open("qml/Main.qml", "r", encoding="utf-8") as f:
        main_qml = f.read()
    check("Shotgun {" in main_qml, "Main.qml instantiates Shotgun weapon component")
    check("savedHasShotgun" in main_qml, "Main.qml preserves and restores Shotgun stats on level transition")
    check("shotgunWeapon.update(frameTime)" in main_qml, "Main.qml updates shotgun in game loop")
    check("consumeShotgunTile" in main_qml and "consumeShotgunAmmoTile" in main_qml, "Main.qml checks Shotgun & cartridge tile pickup")
    check("shotgunHolder" in main_qml, "Main.qml includes 3D first-person voxel Shotgun model with recoil/reload anims")
    check("Key_4" in main_qml, "Main.qml supports Key 4 direct weapon selection for Shotgun")
    check("hasShotgun: player.hasShotgun" in main_qml, "Main.qml passes hasShotgun to HUD")

    print(f"\nOVERALL RESULT: {'ALL PASS!' if all_passed else 'SOME CHECKS FAILED'}")
    return all_passed

if __name__ == '__main__':
    verify_all()
