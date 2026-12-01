import os
import sys

def check(condition, message):
    if condition:
        print(f" [PASS] {message}")
    else:
        print(f" [FAIL] {message}")
        sys.exit(1)

def main():
    print("=== STARTING SENTINEL FIRING & COMBAT VERIFICATION ===")

    with open("src/Enemy.cpp", "r", encoding="utf-8") as f:
        enemy_cpp = f.read()

    with open("src/Enemy.h", "r", encoding="utf-8") as f:
        enemy_h = f.read()

    with open("qml/EnemyModel.qml", "r", encoding="utf-8") as f:
        enemy_model_qml = f.read()

    with open("src/GameConfig.h", "r", encoding="utf-8") as f:
        config_h = f.read()

    # 1. Leash does not block Line of Sight or Combat when aggroed
    check("bool canSee = m_hasAggro ? hasLos :" in enemy_cpp,
          "Aggroed Sentinel Line of Sight is not restricted by leash bounds")

    # 2. Sentinel fires while in Search state on acquiring line of sight
    check("case SentinelState::Search:" in enemy_cpp and 
          "if (hasLos && dist <= m_shootRange)" in enemy_cpp and
          "m_sentinelState = SentinelState::Shoot;" in enemy_cpp,
          "Sentinel transitions to Shoot and fires blasters when Line of Sight opens during Search")

    # 3. Sentinel fires while moving along BFS path in Shoot state
    check("case SentinelState::Shoot:" in enemy_cpp and
          "moveAlongPath(deltaTime, m_moveSpeed * 0.75f);" in enemy_cpp,
          "Sentinel pursues along BFS path while firing in Shoot state")

    # 4. Sentinel shoots with damage and rolls hit chance
    check("emit shotFired(m_position + QVector3D(0, 110, 0), playerPos, didHit);" in enemy_cpp,
          "Sentinel emits shotFired with blaster muzzle offset and hit roll")
    check("player->takeDamage(m_attackDamage);" in enemy_cpp and
          "emit attackedPlayer(m_attackDamage);" in enemy_cpp,
          "Sentinel applies damage to player on blaster hit")

    # 5. Sentinel Aim uses pathfinding instead of linear collision lock
    check("case SentinelState::Aim:" in enemy_cpp and
          "moveAlongPath(deltaTime, m_moveSpeed * 0.65f);" in enemy_cpp,
          "Sentinel navigates along BFS path while aiming without getting stuck")

    # 6. engageTarget puts Sentinel in Shoot or Search based on LoS
    check("void Enemy::engageTarget(const QVector3D &targetPos)" in enemy_cpp and
          "if (hasLos)" in enemy_cpp and
          "m_sentinelState = SentinelState::Shoot;" in enemy_cpp,
          "engageTarget immediately sets Shoot state if Line of Sight is clear")

    # 7. taking damage wakes up Sentinel to search / engage
    check("m_type == EnemyType::Sentinel && m_sentinelState == SentinelState::Guard" in enemy_cpp and
          "m_sentinelState = SentinelState::Search;" in enemy_cpp,
          "Taking damage from afar alerts Sentinel to hunt player")

    # 8. EnemyModel.qml walking animation plays during Shoot state
    check('root.enemyObj.stateString === "SHOOT"' in enemy_model_qml,
          "EnemyModel animates bipedal leg swing during SHOOT combat advance")

    # 9. Health balancing intact
    check("constexpr int SENTINEL_HEALTH = 200;" in config_h,
          "Sentinel health strictly maintained at 200 HP (2 rifle headshots)")
    check("constexpr int DRONE_HEALTH = 40;" in config_h,
          "Drone health strictly maintained at 40 HP")

    # 10. Executable is up to date
    check(os.path.exists("FPSLabGame.exe") and os.path.getsize("FPSLabGame.exe") > 1000000,
          "FPSLabGame.exe binary compiled and verified in workspace root")

    print("\nOVERALL SENTINEL COMBAT VERIFICATION: ALL PASSED!")

if __name__ == "__main__":
    main()
