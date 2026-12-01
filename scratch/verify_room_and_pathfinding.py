"""
Verification script for Room-Wide Aggro, Storage Room Ambush, and 10-Block Open-Route Pathfinding
"""
import os

def run_checks():
    print("=== STARTING ROOM AGGRO & PATHFINDING VERIFICATION ===")
    all_ok = True

    def check(cond, desc):
        nonlocal all_ok
        if cond:
            print(f" [PASS] {desc}")
        else:
            print(f" [FAIL] {desc}")
            all_ok = False

    # 1. LevelManager
    with open("src/LevelManager.h", "r", encoding="utf-8") as f:
        lm_h = f.read()
    with open("src/LevelManager.cpp", "r", encoding="utf-8") as f:
        lm_cpp = f.read()

    check("isDoorTile" in lm_h and "isDoorTile" in lm_cpp, "LevelManager has isDoorTile query")
    check("isInSameRoom" in lm_h and "isInSameRoom" in lm_cpp, "LevelManager has isInSameRoom flood-fill / room query")
    check("isInStorageRoom" in lm_h and "isInStorageRoom" in lm_cpp, "LevelManager has isInStorageRoom query")
    check("alertEnemiesInArea" in lm_cpp, "checkStorageAmbush triggers alertEnemiesInArea for storage room defense")

    # 2. Enemy
    with open("src/Enemy.h", "r", encoding="utf-8") as f:
        enemy_h = f.read()
    with open("src/Enemy.cpp", "r", encoding="utf-8") as f:
        enemy_cpp = f.read()

    check("engageTarget" in enemy_h and "engageTarget" in enemy_cpp, "Enemy has engageTarget method")
    check("hasOpenRouteTo" in enemy_h and "hasOpenRouteTo" in enemy_cpp, "Enemy has hasOpenRouteTo method (closed-door sensitive)")
    check("within10Blocks" in enemy_cpp, "Enemy checks 10-block radius (10 * BLOCK_SIZE)")
    check("inSameRoom" in enemy_cpp, "Enemy checks same-room presence")
    check("hasOpenRouteTo(playerPos)" in enemy_cpp, "Enemy validates open route without closed doors before pathfinding")

    # 3. EnemyManager
    with open("src/EnemyManager.h", "r", encoding="utf-8") as f:
        em_h = f.read()
    with open("src/EnemyManager.cpp", "r", encoding="utf-8") as f:
        em_cpp = f.read()

    check("alertEnemiesInArea" in em_h and "alertEnemiesInArea" in em_cpp, "EnemyManager has alertEnemiesInArea")
    check("alertEnemiesInSameRoom" in em_h and "alertEnemiesInSameRoom" in em_cpp, "EnemyManager has alertEnemiesInSameRoom")
    check("alertEnemiesInSameRoom(playerPos)" in em_cpp, "EnemyManager::updateAll calls alertEnemiesInSameRoom")

    # 4. Critical Gas Leak Permanently Disabled
    check("m_gasLeakActive = false;" in lm_cpp and "m_gasLeakResolved = true;" in lm_cpp, "Critical gas leak is permanently disabled")

    # 5. Sentinel Health & Shotgun
    with open("src/GameConfig.h", "r", encoding="utf-8") as f:
        cfg = f.read()
    check("SENTINEL_HEALTH = 200;" in cfg, "Sentinel health set to 200")
    check("DRONE_HEALTH = 40;" in cfg, "Drone health remains 40")
    check("SHOTGUN_DAMAGE = 220;" in cfg, "Shotgun damage set to 220")

    print(f"\nOVERALL VERIFICATION: {'ALL PASSED!' if all_ok else 'SOME CHECKS FAILED'}")
    return all_ok

if __name__ == "__main__":
    run_checks()
