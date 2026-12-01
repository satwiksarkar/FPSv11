#include "Enemy.h"
#include "Player.h"
#include "GameWorld.h"
#include "GameManager.h"
#include "LevelManager.h"
#include "CollisionSystem.h"
#include "GameConfig.h"
#include <QtMath>
#include <QDebug>
#include <QRandomGenerator>
#include <QQueue>
#include <QSet>

// ==================== CONSTRUCTOR ====================

Enemy::Enemy(EnemyType type, QObject *parent)
    : QObject(parent)
    , m_type(type)
    , m_healthSystem(nullptr)
    , m_world(nullptr)
    , m_isActive(false)
    , m_position(0.0f, 0.0f, 0.0f)
    , m_rotationY(0.0f)
    , m_droneState(DroneState::Idle)
    , m_sentinelState(SentinelState::Guard)
    , m_lastSeenPlayerPos(0.0f, 0.0f, 0.0f)
    , m_aimTimer(0.0f)
    , m_searchTimer(0.0f)
    , m_attackTimer(0.0f)
    , m_pathfindTimer(0.0f)
    , m_isShooting(false)
    , m_muzzleFlashTimer(0.0f)
    , m_canShoot(false)
    , m_bfsPath()
    , m_currentPathIndex(0)
    , m_preferredTargetId(-1)
    , m_aggroPriorityTimer(0.0f)
    , m_remoteTargetPos(0.0f, 0.0f, 0.0f)
    , m_remoteTargetRotY(0.0f)
    , m_hasRemoteTarget(false)
    , m_spawnPosition(0.0f, 0.0f, 0.0f)
    , m_currentPatrolIndex(0)
    , m_isLeashed(false)
    , m_leashBounds()
    , m_hasAggro(false)
{
    // Set type-specific constants
    if (m_type == EnemyType::Drone) {
        m_maxHp = GameConfig::DRONE_HEALTH;
        m_moveSpeed = GameConfig::DRONE_SPEED;
        m_attackRange = GameConfig::DRONE_ATTACK_RANGE;
        m_attackCooldown = GameConfig::DRONE_ATTACK_COOLDOWN;
        m_attackDamage = GameConfig::DRONE_MELEE_DAMAGE;
        m_detectRange = GameConfig::DRONE_DETECT_RANGE;        // Expanded detect range for Drones
        m_canShoot = false;             // Default melee drone, set to true for shooter drones
        m_shootRange = GameConfig::DRONE_SHOOT_RANGE;         // Expanded range for shooter drone variants
        m_hitChance = 0.65f;
        m_aimDuration = 0.0f;
        m_searchDuration = 0.0f;
        m_scoreValue = 50;              // Drone small score
    } else {
        m_maxHp = GameConfig::SENTINEL_HEALTH;
        m_moveSpeed = 150.0f;           // Sentinel move speed for search/reposition
        m_attackRange = 0.0f;           // Sentinels don't melee
        m_attackCooldown = GameConfig::SENTINEL_SHOOT_INTERVAL;
        m_attackDamage = GameConfig::SENTINEL_DAMAGE;
        m_detectRange = GameConfig::SENTINEL_RANGE_TILES * GameConfig::BLOCK_SIZE;
        m_shootRange = GameConfig::SENTINEL_ATTACK_RADIUS;
        m_hitChance = GameConfig::SENTINEL_ACCURACY;
        m_canShoot = true;
        m_aimDuration = 0.6f;           // Snappy aim delay on first sight
        m_searchDuration = 6.0f;        // Persistent search at last seen position
        m_scoreValue = 150;             // Sentinel larger score
    }

    m_healthSystem = new HealthSystem(m_maxHp, this);

    connect(m_healthSystem, &HealthSystem::healthChanged, this, &Enemy::healthChanged);
    connect(m_healthSystem, &HealthSystem::died, this, [this]() {
        m_hasAggro = false;
        emit engagedChanged(false);
        if (m_type == EnemyType::Drone) {
            m_droneState = DroneState::Dead;
        } else {
            m_sentinelState = SentinelState::Dead;
        }
        qDebug() << "[Enemy]" << (m_type == EnemyType::Drone ? "Drone" : "Sentinel") << "eliminated!";
        emit stateChanged(state());
        emit died();
    });
}

// ==================== PROPERTY GETTERS ====================

HealthSystem* Enemy::healthSystem() const { return m_healthSystem; }
Enemy::EnemyType Enemy::enemyType() const { return m_type; }

QVector3D Enemy::position() const { return m_position; }

void Enemy::setPosition(const QVector3D &pos) {
    if (m_position != pos) {
        m_position = pos;
        emit positionChanged(m_position);
    }
}

float Enemy::rotationY() const { return m_rotationY; }

int Enemy::health() const { return m_healthSystem->health(); }
int Enemy::maxHealth() const { return m_healthSystem->maxHealth(); }
bool Enemy::isDead() const { return m_healthSystem->isDead(); }

bool Enemy::isActive() const { return m_isActive; }

void Enemy::setActive(bool active) {
    if (m_isActive != active) {
        m_isActive = active;
        emit activeChanged(active);
        emit visibleChanged();
    }
}

bool Enemy::isVisible() const {
    return m_isActive && !isDead();
}

int Enemy::scoreValue() const { return m_scoreValue; }

Enemy::EnemyState Enemy::state() const {
    if (m_type == EnemyType::Drone) {
        switch (m_droneState) {
        case DroneState::Idle:   return EnemyState::Idle;
        case DroneState::Chase:  return EnemyState::Chase;
        case DroneState::Attack: return EnemyState::Attack;
        case DroneState::Dead:   return EnemyState::Dead;
        }
    } else {
        switch (m_sentinelState) {
        case SentinelState::Guard:  return EnemyState::Guard;
        case SentinelState::Detect: return EnemyState::Detect;
        case SentinelState::Aim:    return EnemyState::Aim;
        case SentinelState::Shoot:  return EnemyState::Shoot;
        case SentinelState::Search: return EnemyState::Search;
        case SentinelState::Dead:   return EnemyState::Dead;
        }
    }
    return EnemyState::Dead;
}

QString Enemy::stateString() const {
    switch (state()) {
    case EnemyState::Idle:   return QStringLiteral("IDLE");
    case EnemyState::Chase:  return QStringLiteral("CHASE");
    case EnemyState::Attack: return QStringLiteral("ATTACK");
    case EnemyState::Guard:  return QStringLiteral("GUARD");
    case EnemyState::Detect: return QStringLiteral("DETECT");
    case EnemyState::Aim:    return QStringLiteral("AIM");
    case EnemyState::Shoot:  return QStringLiteral("SHOOT");
    case EnemyState::Search: return QStringLiteral("SEARCH");
    case EnemyState::Dead:   return QStringLiteral("DEAD");
    }
    return QStringLiteral("UNKNOWN");
}

bool Enemy::isAttacking() const {
    return state() == EnemyState::Attack || state() == EnemyState::Shoot;
}

bool Enemy::isShooting() const { return m_isShooting; }

bool Enemy::canShoot() const { return m_canShoot; }

void Enemy::setCanShoot(bool canShoot) {
    if (m_canShoot != canShoot) {
        m_canShoot = canShoot;
        emit canShootChanged(m_canShoot);
    }
}

bool Enemy::isEngaged() const { return m_hasAggro; }
bool Enemy::hasAggro() const { return m_hasAggro; }
void Enemy::setEngaged(bool engaged) {
    if (m_hasAggro != engaged) {
        m_hasAggro = engaged;
        emit engagedChanged(m_hasAggro);
    }
}
void Enemy::setAggro(bool aggro) {
    setEngaged(aggro);
}

GameWorld* Enemy::world() const { return m_world; }

void Enemy::setWorld(GameWorld *world) {
    if (m_world != world) {
        m_world = world;
    }
}

// ==================== MAIN UPDATE ====================

void Enemy::update(float deltaTime, const QVector3D &playerPos,
                   Player *player, GameManager *gameManager)
{
    QList<TargetInfo> targets;
    TargetInfo localTarget;
    localTarget.id = 1;
    localTarget.position = playerPos;
    localTarget.isAlive = (!player || !player->isDead());
    localTarget.localPlayer = player;
    targets.append(localTarget);

    updateWithTargets(deltaTime, targets, gameManager);
}

void Enemy::updateWithTargets(float deltaTime, const QList<TargetInfo> &targets, GameManager *gameManager)
{
    if (!m_isActive || isDead() || deltaTime <= 0.0f) return;

    // Check game state - don't update if paused or story
    if (gameManager && (gameManager->isPaused() || gameManager->isStoryText())) return;

    // Process muzzle flash timer
    if (m_muzzleFlashTimer > 0.0f) {
        m_muzzleFlashTimer -= deltaTime;
        if (m_muzzleFlashTimer <= 0.0f) {
            m_isShooting = false;
            emit isShootingChanged(false);
        }
    }

    // Attack cooldown
    if (m_attackTimer > 0.0f) {
        m_attackTimer -= deltaTime;
    }

    // Attacker aggro priority timer
    if (m_aggroPriorityTimer > 0.0f) {
        m_aggroPriorityTimer -= deltaTime;
        if (m_aggroPriorityTimer <= 0.0f) {
            m_preferredTargetId = -1;
        }
    }

    // Anti-clipping / Unstuck recovery: ensure enemies never remain inside crates or walls
    if (m_world && m_world->levelManager()) {
        LevelManager *lm = m_world->levelManager();
        float bs = GameConfig::BLOCK_SIZE;
        int curC = qFloor(m_position.x() / bs);
        int curR = qFloor(m_position.z() / bs);
        if (lm->isSolidTile(curR, curC)) {
            float bestDistSq = 1e9f;
            QVector3D bestPos = m_position;
            for (int dr = -2; dr <= 2; ++dr) {
                for (int dc = -2; dc <= 2; ++dc) {
                    if (dr == 0 && dc == 0) continue;
                    int nr = curR + dr;
                    int nc = curC + dc;
                    if (nr >= 0 && nr < lm->mapHeight() && nc >= 0 && nc < lm->mapWidth() && !lm->isSolidTile(nr, nc)) {
                        QVector3D candidate((nc + 0.5f) * bs, 0.0f, (nr + 0.5f) * bs);
                        float dSq = (candidate - m_position).lengthSquared();
                        if (dSq < bestDistSq) {
                            bestDistSq = dSq;
                            bestPos = candidate;
                        }
                    }
                }
            }
            if (bestDistSq < 1e8f) {
                m_position = bestPos;
                emit positionChanged(m_position);
            }
        }
    }

    // Pathfinding refresh timer
    m_pathfindTimer -= deltaTime;

    // Select best living target across Host and all remote Clients
    bool anyShouldEngage = false;
    TargetInfo chosenTarget;
    chosenTarget.id = -1;
    chosenTarget.position = m_position;
    chosenTarget.isAlive = false;
    chosenTarget.localPlayer = nullptr;

    float bestLosDist = 1e9f;
    float bestEngageDist = 1e9f;
    float bestAnyDist = 1e9f;
    int losIdx = -1;
    int engageIdx = -1;
    int anyIdx = -1;
    int prefLosIdx = -1;
    int prefAliveIdx = -1;
    float prefLosDist = 1e9f;

    for (int i = 0; i < targets.size(); ++i) {
        const TargetInfo &t = targets[i];
        if (!t.isAlive) continue;

        float dx = t.position.x() - m_position.x();
        float dz = t.position.z() - m_position.z();
        float dist = qSqrt(dx * dx + dz * dz);

        bool hasLos = hasLineOfSight(t.position);
        bool inSameRoom = false;
        if (m_world && m_world->levelManager()) {
            inSameRoom = m_world->levelManager()->isInSameRoom(m_position, t.position);
        }
        bool within10Blocks = (dist <= 10.0f * GameConfig::BLOCK_SIZE);
        bool hasOpenRoute = (!hasLos && !inSameRoom && within10Blocks) ? hasOpenRouteTo(t.position) : false;
        bool canEngage = hasLos || inSameRoom || (within10Blocks && hasOpenRoute);

        if (canEngage) {
            anyShouldEngage = true;
        }

        if (t.id == m_preferredTargetId && m_aggroPriorityTimer > 0.0f) {
            prefAliveIdx = i;
            if (hasLos) {
                prefLosIdx = i;
                prefLosDist = dist;
            }
        }

        if (hasLos && dist < bestLosDist) {
            bestLosDist = dist;
            losIdx = i;
        }
        if (canEngage && dist < bestEngageDist) {
            bestEngageDist = dist;
            engageIdx = i;
        }
        if (dist < bestAnyDist) {
            bestAnyDist = dist;
            anyIdx = i;
        }
    }

    int chosenIdx = -1;
    if (prefLosIdx >= 0 && prefLosDist <= bestLosDist * 1.4f) {
        chosenIdx = prefLosIdx;
    } else if (losIdx >= 0) {
        chosenIdx = losIdx;
    } else if (prefAliveIdx >= 0 && m_hasAggro) {
        chosenIdx = prefAliveIdx;
    } else if (engageIdx >= 0) {
        chosenIdx = engageIdx;
    } else if (anyIdx >= 0) {
        chosenIdx = anyIdx;
    }

    if (chosenIdx >= 0) {
        chosenTarget = targets[chosenIdx];
    }

    // Dispatch to type-specific update
    if (m_type == EnemyType::Drone) {
        updateDrone(deltaTime, chosenTarget.position, chosenTarget.localPlayer,
                    chosenTarget.id, chosenTarget.isAlive, anyShouldEngage);
    } else {
        updateSentinel(deltaTime, chosenTarget.position, chosenTarget.localPlayer,
                       chosenTarget.id, chosenTarget.isAlive, anyShouldEngage);
    }
}

// ==================== DRONE FSM ====================

void Enemy::updateDrone(float deltaTime, const QVector3D &playerPos, Player *player,
                        int targetId, bool targetAlive, bool anyShouldEngage)
{
    EnemyState prevState = state();

    float dx = playerPos.x() - m_position.x();
    float dz = playerPos.z() - m_position.z();
    float dist = qSqrt(dx * dx + dz * dz);

    bool hasLos = targetAlive && hasLineOfSight(playerPos);

    // 1. Same-room awareness: all enemies in the room immediately engage the player
    bool inSameRoom = false;
    if (targetAlive && m_world && m_world->levelManager()) {
        inSameRoom = m_world->levelManager()->isInSameRoom(m_position, playerPos);
    }

    // 2. 10-block radius engagement: if player is within 10 blocks (1000 units),
    // drone can pathfind if there is an open route (no closed doors in between)
    bool within10Blocks = (targetAlive && dist <= 10.0f * GameConfig::BLOCK_SIZE);
    bool hasOpenRoute = false;
    if (within10Blocks) {
        hasOpenRoute = hasOpenRouteTo(playerPos);
    }

    bool shouldEngage = anyShouldEngage || hasLos || inSameRoom || (within10Blocks && hasOpenRoute);

    if (shouldEngage && targetAlive) {
        if (!m_hasAggro) {
            m_hasAggro = true;
            emit engagedChanged(true);
        }
        if (m_droneState == DroneState::Idle) {
            m_droneState = DroneState::Chase;
            m_pathfindTimer = 0.0f;
        }
    }

    if (!targetAlive) {
        m_hasAggro = false;
        emit engagedChanged(false);
    }

    if (targetAlive && dist <= m_attackRange && hasLos) {
        // CLOSE-RANGE ATTACK: Direct line of sight to damage player
        m_droneState = DroneState::Attack;
        faceTarget(playerPos);

        if (m_attackTimer <= 0.0f) {
            m_attackTimer = m_attackCooldown;
            if (player && !player->isDead()) {
                player->takeDamage(m_attackDamage);
                emit attackedPlayer(m_attackDamage);
                qDebug() << "[Drone] Close-range contact damage:" << m_attackDamage;
            } else if (targetId > 0 && !player) {
                qDebug() << "[MP-HOST] Drone melee locked onto remote P" << targetId << "-> sending player_damaged:" << m_attackDamage;
                emit attackedRemotePlayer(targetId, m_attackDamage, m_position.x(), m_position.z());
            }
        }
    } else if (m_hasAggro && targetAlive) {
        // PERSISTENT ENGAGEMENT: Once aggroed, continue pursuing/firing until destroyed or all players down
        if (m_canShoot && dist <= m_shootRange && hasLos) {
            faceTarget(playerPos);
            m_droneState = DroneState::Chase;

            if (m_pathfindTimer <= 0.0f) {
                m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                computeBFSPath(playerPos);
            }
            if (dist > m_attackRange * 1.5f) {
                moveAlongPath(deltaTime, m_moveSpeed * 0.75f);
            }

            if (m_attackTimer <= 0.0f) {
                m_attackTimer = m_attackCooldown;

                double roll = QRandomGenerator::global()->generateDouble();
                bool didHit = (roll <= m_hitChance);

                m_isShooting = true;
                m_muzzleFlashTimer = 0.12f;
                emit isShootingChanged(true);

                if (didHit) {
                    if (player && !player->isDead()) {
                        player->takeDamage(m_attackDamage);
                        emit attackedPlayer(m_attackDamage);
                    } else if (targetId > 0 && !player) {
                        qDebug() << "[MP-HOST] Drone shot locked onto remote P" << targetId << "-> sending player_damaged:" << m_attackDamage;
                        emit attackedRemotePlayer(targetId, m_attackDamage, m_position.x(), m_position.z());
                    }
                }

                emit shotFired(m_position + QVector3D(0, 85, 0), playerPos, didHit);
                qDebug() << "[Shooter Drone] Plasma bolt fired at P" << targetId << (didHit ? "HIT" : "MISS");
            }
        } else {
            // Melee drone or pursuing along BFS path to regain line of sight
            m_droneState = DroneState::Chase;

            if (m_pathfindTimer <= 0.0f) {
                m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                computeBFSPath(playerPos);
            }

            moveAlongPath(deltaTime, m_moveSpeed);
            faceTarget(playerPos);
        }
    } else {
        // IDLE: no living player aggroed
        m_droneState = DroneState::Idle;
    }

    if (state() != prevState) {
        emit stateChanged(state());
    }
}

// ==================== SENTINEL FSM ====================

void Enemy::updateSentinel(float deltaTime, const QVector3D &playerPos, Player *player,
                           int targetId, bool targetAlive, bool anyShouldEngage)
{
    EnemyState prevState = state();

    float dx = playerPos.x() - m_position.x();
    float dz = playerPos.z() - m_position.z();
    float dist = qSqrt(dx * dx + dz * dz);

    bool hasLos = targetAlive && hasLineOfSight(playerPos);

    // 1. Same-room awareness: all enemies in the room immediately engage the player
    bool inSameRoom = false;
    if (targetAlive && m_world && m_world->levelManager()) {
        inSameRoom = m_world->levelManager()->isInSameRoom(m_position, playerPos);
    }

    // 2. 10-block radius engagement: if player is within 10 blocks (1000 units),
    // sentinel can pathfind if there is an open route (no closed doors in between)
    bool within10Blocks = (targetAlive && dist <= 10.0f * GameConfig::BLOCK_SIZE);
    bool hasOpenRoute = false;
    if (within10Blocks) {
        hasOpenRoute = hasOpenRouteTo(playerPos);
    }

    // Unalerted sentinels can see player if in Line of Sight (or within leash patrol)
    bool withinLeash = true;
    if (m_isLeashed && !m_leashBounds.isNull()) {
        withinLeash = m_leashBounds.contains(playerPos.x(), playerPos.z())
                   && m_leashBounds.contains(m_position.x(), m_position.z());
    }

    // Persistent aggro: once engaged, leash bounds NEVER inhibit line of sight or combat engagement!
    bool canSee = m_hasAggro ? hasLos : (hasLos && (withinLeash || dist <= 1000.0f));
    bool shouldEngage = anyShouldEngage || hasLos || inSameRoom || (within10Blocks && hasOpenRoute);

    if (shouldEngage && targetAlive) {
        if (!m_hasAggro) {
            m_hasAggro = true;
            emit engagedChanged(true);
        }
    }

    // Cancel aggro if all players dead
    if (!targetAlive) {
        m_hasAggro = false;
        emit engagedChanged(false);
    }

    switch (m_sentinelState) {
    case SentinelState::Guard:
        if (targetAlive && (m_hasAggro || shouldEngage)) {
            m_lastSeenPlayerPos = playerPos;
            m_pathfindTimer = 0.0f;
            if (hasLos) {
                m_sentinelState = SentinelState::Detect;
                m_aimTimer = 0.35f;
            } else {
                m_sentinelState = SentinelState::Search;
                m_searchTimer = m_searchDuration;
            }
            qDebug() << "[Sentinel] Guard alerted! Target P" << targetId << "Dist:" << dist << "LoS:" << hasLos;
        } else if (!m_patrolWaypoints.isEmpty()) {
            // Active tactical patrol along sector waypoints
            QVector3D targetWp = m_patrolWaypoints[m_currentPatrolIndex];
            float wdx = targetWp.x() - m_position.x();
            float wdz = targetWp.z() - m_position.z();
            float wDist = qSqrt(wdx * wdx + wdz * wdz);
            if (wDist < 45.0f) {
                m_currentPatrolIndex = (m_currentPatrolIndex + 1) % m_patrolWaypoints.size();
                targetWp = m_patrolWaypoints[m_currentPatrolIndex];
            }
            if (m_pathfindTimer <= 0.0f) {
                m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                computeBFSPath(targetWp);
            }
            moveAlongPath(deltaTime, 65.0f); // Deliberate patrol pace
            faceTarget(targetWp);
        }
        break;

    case SentinelState::Detect:
        faceTarget(playerPos);
        if (!hasLos && !m_hasAggro) {
            m_sentinelState = SentinelState::Guard;
        } else if (!hasLos && m_hasAggro) {
            m_sentinelState = SentinelState::Search;
            m_searchTimer = m_searchDuration;
            m_pathfindTimer = 0.0f;
        } else {
            m_lastSeenPlayerPos = playerPos;
            m_aimTimer = 0.35f;
            m_sentinelState = SentinelState::Aim;
        }
        break;

    case SentinelState::Aim:
        faceTarget(playerPos);
        if (!hasLos && !m_hasAggro) {
            m_sentinelState = SentinelState::Guard;
        } else if (!hasLos && m_hasAggro) {
            m_sentinelState = SentinelState::Search;
            m_searchTimer = m_searchDuration;
            m_pathfindTimer = 0.0f;
        } else {
            m_lastSeenPlayerPos = playerPos;

            // Advance steadily along BFS path while acquiring lock
            if (dist > 280.0f) {
                if (m_pathfindTimer <= 0.0f) {
                    m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                    computeBFSPath(playerPos);
                }
                moveAlongPath(deltaTime, m_moveSpeed * 0.65f);
            }

            m_aimTimer -= deltaTime;
            if (m_aimTimer <= 0.0f) {
                m_sentinelState = SentinelState::Shoot;
                m_attackTimer = 0.0f; // Fire immediately once aimed
            }
        }
        break;

    case SentinelState::Shoot:
        if (m_hasAggro && targetAlive) {
            if (!hasLos) {
                // Target broke line of sight: hunt down along BFS path in Search mode
                m_sentinelState = SentinelState::Search;
                m_searchTimer = m_searchDuration;
                m_pathfindTimer = 0.0f;
                computeBFSPath(playerPos);
                moveAlongPath(deltaTime, m_moveSpeed);
                break;
            }

            faceTarget(playerPos);
            m_lastSeenPlayerPos = playerPos;

            // Tactical combat maneuvering along BFS path:
            if (dist > 280.0f) {
                if (m_pathfindTimer <= 0.0f) {
                    m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                    computeBFSPath(playerPos);
                }
                moveAlongPath(deltaTime, m_moveSpeed * 0.75f);
            } else if (dist < 160.0f) {
                // Back up slightly if player gets point-blank
                QVector3D backDir(-dx / dist, 0.0f, -dz / dist);
                QVector3D nextPos = m_position + backDir * (m_moveSpeed * 0.4f * deltaTime);
                if (m_world) {
                    m_position = m_world->resolveCollision(m_position, nextPos, 35.0f);
                } else {
                    m_position = nextPos;
                }
                emit positionChanged(m_position);
            }

            // Fire plasma blasters
            if (m_attackTimer <= 0.0f && dist <= m_shootRange) {
                m_attackTimer = m_attackCooldown;

                double roll = QRandomGenerator::global()->generateDouble();
                bool didHit = (roll <= m_hitChance);

                m_isShooting = true;
                m_muzzleFlashTimer = 0.14f;
                emit isShootingChanged(true);

                if (didHit) {
                    if (player && !player->isDead()) {
                        player->takeDamage(m_attackDamage);
                        emit attackedPlayer(m_attackDamage);
                    } else if (targetId > 0 && !player) {
                        qDebug() << "[MP-HOST] Drone shot locked onto remote P" << targetId << "-> sending player_damaged:" << m_attackDamage;
                        emit attackedRemotePlayer(targetId, m_attackDamage, m_position.x(), m_position.z());
                    }
                }

                emit shotFired(m_position + QVector3D(0, 110, 0), playerPos, didHit);
                qDebug() << "[Sentinel] Heavy blaster fired at P" << targetId << (didHit ? "HIT" : "MISS") << "Dist:" << dist;
            }
        } else {
            m_sentinelState = SentinelState::Guard;
        }
        break;

    case SentinelState::Search:
        if (m_hasAggro && targetAlive) {
            // Check if player is visible in line of sight while pathfinding
            if (hasLos && dist <= m_shootRange) {
                // Re-acquired target! Transition to Shoot and engage with blasters immediately
                m_sentinelState = SentinelState::Shoot;
                m_lastSeenPlayerPos = playerPos;
                faceTarget(playerPos);

                if (dist > 280.0f) {
                    moveAlongPath(deltaTime, m_moveSpeed * 0.75f);
                }

                if (m_attackTimer <= 0.0f) {
                    m_attackTimer = m_attackCooldown;
                    double roll = QRandomGenerator::global()->generateDouble();
                    bool didHit = (roll <= m_hitChance);

                    m_isShooting = true;
                    m_muzzleFlashTimer = 0.14f;
                    emit isShootingChanged(true);

                    if (didHit) {
                        if (player && !player->isDead()) {
                            player->takeDamage(m_attackDamage);
                            emit attackedPlayer(m_attackDamage);
                        } else if (targetId > 0 && !player) {
                            qDebug() << "[MP-HOST] Sentinel Search locked onto remote P" << targetId << "-> sending player_damaged:" << m_attackDamage;
                            emit attackedRemotePlayer(targetId, m_attackDamage, m_position.x(), m_position.z());
                        }
                    }

                    emit shotFired(m_position + QVector3D(0, 110, 0), playerPos, didHit);
                    qDebug() << "[Sentinel] Heavy blaster fired while pursuing P" << targetId << (didHit ? "HIT" : "MISS");
                }
                break;
            }

            // Line of sight not yet established: pathfind aggressively toward player position
            if (m_pathfindTimer <= 0.0f) {
                m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                computeBFSPath(playerPos);
            }
            moveAlongPath(deltaTime, m_moveSpeed);
            faceTarget(playerPos);
        } else {
            // Unaggroed or target dead: investigate last seen position or return to guard
            if (m_pathfindTimer <= 0.0f) {
                m_pathfindTimer = GameConfig::ENEMY_PATHFIND_REFRESH;
                computeBFSPath(m_lastSeenPlayerPos);
            }
            moveAlongPath(deltaTime, m_moveSpeed * 0.6f);

            m_searchTimer -= deltaTime;
            if (m_searchTimer <= 0.0f) {
                m_sentinelState = SentinelState::Guard;
                m_currentPathIndex = 0;
                if (!m_patrolWaypoints.isEmpty()) {
                    computeBFSPath(m_patrolWaypoints[m_currentPatrolIndex]);
                } else {
                    computeBFSPath(m_spawnPosition);
                }
                qDebug() << "[Sentinel] Search complete, returning to GUARD/PATROL.";
            }
        }
        break;

    case SentinelState::Dead:
        break;
    }

    if (state() != prevState) {
        emit stateChanged(state());
    }
}

void Enemy::engageTarget(const QVector3D &targetPos)
{
    if (!m_hasAggro) {
        m_hasAggro = true;
        emit engagedChanged(true);
    }
    m_lastSeenPlayerPos = targetPos;
    faceTarget(targetPos);

    if (m_type == EnemyType::Drone) {
        m_droneState = DroneState::Chase;
    } else {
        bool hasLos = hasLineOfSight(targetPos);
        if (hasLos) {
            m_sentinelState = SentinelState::Shoot;
        } else {
            m_sentinelState = SentinelState::Search;
            m_searchTimer = m_searchDuration;
        }
    }
    m_pathfindTimer = 0.0f;
    computeBFSPath(targetPos);
}

void Enemy::engageTargetFrom(int attackerId, const QVector3D &targetPos)
{
    if (attackerId > 0) {
        m_preferredTargetId = attackerId;
        m_aggroPriorityTimer = 5.0f;
    }
    engageTarget(targetPos);
}

bool Enemy::hasOpenRouteTo(const QVector3D &targetPos)
{
    if (!m_world || !m_world->levelManager()) return false;

    // Direct line of sight ray (collides with walls and closed doors)
    if (hasLineOfSight(targetPos)) {
        return true;
    }

    // Try finding an unobstructed path via BFS (which treats closed doors as solid)
    computeBFSPath(targetPos);
    return !m_bfsPath.isEmpty();
}

// ==================== BFS PATHFINDING ====================

void Enemy::computeBFSPath(const QVector3D &targetPos)
{
    m_bfsPath.clear();
    m_currentPathIndex = 0;

    if (!m_world || !m_world->levelManager()) return;

    LevelManager *lm = m_world->levelManager();
    float bs = GameConfig::BLOCK_SIZE;
    int mapW = lm->mapWidth();
    int mapH = lm->mapHeight();

    // Convert world positions to tile coordinates
    int startCol = qFloor(m_position.x() / bs);
    int startRow = qFloor(m_position.z() / bs);
    int endCol = qFloor(targetPos.x() / bs);
    int endRow = qFloor(targetPos.z() / bs);

    // Clamp to map bounds
    startCol = qBound(0, startCol, mapW - 1);
    startRow = qBound(0, startRow, mapH - 1);
    endCol = qBound(0, endCol, mapW - 1);
    endRow = qBound(0, endRow, mapH - 1);

    if (startCol == endCol && startRow == endRow) {
        return;
    }

    // Direct line of sight short-circuit when close
    float dx = targetPos.x() - m_position.x();
    float dz = targetPos.z() - m_position.z();
    if ((dx * dx + dz * dz) < (3.5f * bs * 3.5f * bs) && hasLineOfSight(targetPos)) {
        m_bfsPath.append(qMakePair(endRow, endCol));
        return;
    }

    // If start is solid (enemy stuck), escape to nearest non-solid floor tile
    if (lm->isSolidTile(startRow, startCol)) {
        bool foundEscape = false;
        for (int dr = -1; dr <= 1 && !foundEscape; ++dr) {
            for (int dc = -1; dc <= 1 && !foundEscape; ++dc) {
                int nr = startRow + dr;
                int nc = startCol + dc;
                if (nr >= 0 && nr < mapH && nc >= 0 && nc < mapW && !lm->isSolidTile(nr, nc)) {
                    startRow = nr;
                    startCol = nc;
                    m_position = QVector3D((nc + 0.5f) * bs, 0.0f, (nr + 0.5f) * bs);
                    emit positionChanged(m_position);
                    foundEscape = true;
                }
            }
        }
        if (!foundEscape) return;
    }
    if (lm->isSolidTile(endRow, endCol)) {
        // Find nearest non-solid tile to the target
        bool found = false;
        for (int dr = -1; dr <= 1 && !found; ++dr) {
            for (int dc = -1; dc <= 1 && !found; ++dc) {
                int nr = endRow + dr;
                int nc = endCol + dc;
                if (nr >= 0 && nr < mapH && nc >= 0 && nc < mapW && !lm->isSolidTile(nr, nc)) {
                    endRow = nr;
                    endCol = nc;
                    found = true;
                }
            }
        }
        if (!found) return;
    }

    // Zero-heap-allocation BFS traversal using static reusable vectors and visit token
    int totalCells = mapW * mapH;
    static std::vector<int> s_parent;
    static std::vector<uint32_t> s_visited;
    static uint32_t s_visitToken = 0;
    static std::vector<int> s_queue;

    if (static_cast<int>(s_parent.size()) < totalCells) {
        s_parent.resize(totalCells, -1);
        s_visited.resize(totalCells, 0);
        s_queue.resize(totalCells, 0);
    }

    s_visitToken++;
    if (s_visitToken == 0) {
        std::fill(s_visited.begin(), s_visited.end(), 0);
        s_visitToken = 1;
    }

    int startIdx = startRow * mapW + startCol;
    int endIdx = endRow * mapW + endCol;

    int qHead = 0;
    int qTail = 0;
    s_queue[qTail++] = startIdx;
    s_visited[startIdx] = s_visitToken;
    s_parent[startIdx] = -1;

    // 4-directional neighbors (up, down, left, right)
    const int dRow[4] = {-1, 1, 0, 0};
    const int dCol[4] = {0, 0, -1, 1};

    bool found = false;
    while (qHead < qTail) {
        int cur = s_queue[qHead++];
        if (cur == endIdx) {
            found = true;
            break;
        }

        int curRow = cur / mapW;
        int curCol = cur % mapW;

        for (int i = 0; i < 4; ++i) {
            int nr = curRow + dRow[i];
            int nc = curCol + dCol[i];
            if (nr < 0 || nr >= mapH || nc < 0 || nc >= mapW) continue;

            int nIdx = nr * mapW + nc;
            if (s_visited[nIdx] == s_visitToken) continue;
            if (lm->isSolidTile(nr, nc)) continue;

            s_visited[nIdx] = s_visitToken;
            s_parent[nIdx] = cur;
            s_queue[qTail++] = nIdx;
        }
    }

    if (!found) return;

    // Reconstruct path from end to start
    QList<QPair<int,int>> reversePath;
    int idx = endIdx;
    while (idx != startIdx && idx != -1) {
        int r = idx / mapW;
        int c = idx % mapW;
        reversePath.prepend(qMakePair(r, c));
        idx = s_parent[idx];
    }

    m_bfsPath = reversePath;
    m_currentPathIndex = 0;
}

QVector3D Enemy::getNextPathTarget() const
{
    if (m_currentPathIndex >= m_bfsPath.size()) {
        return m_position; // No target, stay put
    }

    float bs = GameConfig::BLOCK_SIZE;
    auto tile = m_bfsPath[m_currentPathIndex];
    // Center of the tile
    float x = (tile.second + 0.5f) * bs;
    float z = (tile.first + 0.5f) * bs;
    return QVector3D(x, 0.0f, z);
}

// ==================== MOVEMENT ALONG PATH ====================

void Enemy::moveAlongPath(float deltaTime, float speed)
{
    if (m_bfsPath.isEmpty() || m_currentPathIndex >= m_bfsPath.size()) return;

    QVector3D target = getNextPathTarget();
    float dx = target.x() - m_position.x();
    float dz = target.z() - m_position.z();
    float dist = qSqrt(dx * dx + dz * dz);

    // If we're close enough to the current path tile, advance to next
    float arrivalThreshold = GameConfig::BLOCK_SIZE * 0.3f;
    if (dist < arrivalThreshold) {
        m_currentPathIndex++;
        if (m_currentPathIndex >= m_bfsPath.size()) return;
        target = getNextPathTarget();
        dx = target.x() - m_position.x();
        dz = target.z() - m_position.z();
        dist = qSqrt(dx * dx + dz * dz);
        if (dist < 1.0f) return;
    }

    if (dist < 1.0f) return;

    float step = speed * deltaTime;
    QVector3D dir(dx / dist, 0.0f, dz / dist);
    QVector3D intendedPos = m_position + dir * step;

    // Resolve collision with walls
    if (m_world) {
        m_position = m_world->resolveCollision(m_position, intendedPos, 35.0f);
    } else {
        m_position = intendedPos;
    }
    emit positionChanged(m_position);
}

// ==================== LINE OF SIGHT (DDA) ====================

bool Enemy::hasLineOfSight(const QVector3D &targetPos) const
{
    if (!m_world) return true;

    // If enemy itself is inside a solid tile, it has zero line of sight
    if (m_world->levelManager()) {
        LevelManager *lm = m_world->levelManager();
        float bs = GameConfig::BLOCK_SIZE;
        int curC = qFloor(m_position.x() / bs);
        int curR = qFloor(m_position.z() / bs);
        if (lm->isSolidTile(curR, curC)) {
            return false;
        }
    }

    // Ray from enemy eye height to target eye height
    QVector3D eyeOrigin = m_position + QVector3D(0.0f, 110.0f, 0.0f);
    QVector3D targetEye = targetPos + QVector3D(0.0f, 110.0f, 0.0f);

    QVector3D delta = targetEye - eyeOrigin;
    float dist = delta.length();
    if (dist < 1.0f) return true;

    QVector3D dir = delta / dist;
    float outDist = 0.0f;
    QVector3D outHitPos;

    if (m_world->raycastDDA(eyeOrigin, dir, dist, outDist, outHitPos)) {
        // Raycast hit a solid collider before reaching target
        if (outDist < dist - 40.0f) {
            return false;
        }
    }

    return true;
}

// ==================== FACING ====================

void Enemy::faceTarget(const QVector3D &targetPos)
{
    float dx = targetPos.x() - m_position.x();
    float dz = targetPos.z() - m_position.z();
    float angleRad = qAtan2(dx, dz);
    float newRot = qRadiansToDegrees(angleRad);
    if (qAbs(m_rotationY - newRot) > 1.5f) {
        m_rotationY = newRot;
        emit rotationChanged(m_rotationY);
    }
}

// ==================== HIT DETECTION ====================

bool Enemy::intersectRayAABB(const QVector3D &origin, const QVector3D &dir,
                             const QVector3D &boxMin, const QVector3D &boxMax,
                             float &outDist) const
{
    float tmin = 0.0f;
    float tmax = 10000.0f;

    for (int i = 0; i < 3; ++i) {
        float o = (i == 0) ? origin.x() : ((i == 1) ? origin.y() : origin.z());
        float d = (i == 0) ? dir.x() : ((i == 1) ? dir.y() : dir.z());
        float bmin = (i == 0) ? boxMin.x() : ((i == 1) ? boxMin.y() : boxMin.z());
        float bmax = (i == 0) ? boxMax.x() : ((i == 1) ? boxMax.y() : boxMax.z());

        if (qAbs(d) < 1e-6f) {
            if (o < bmin || o > bmax) return false;
        } else {
            float ood = 1.0f / d;
            float t1 = (bmin - o) * ood;
            float t2 = (bmax - o) * ood;
            if (t1 > t2) std::swap(t1, t2);
            tmin = qMax(tmin, t1);
            tmax = qMin(tmax, t2);
            if (tmin > tmax) return false;
        }
    }

    outDist = tmin;
    return true;
}

bool Enemy::checkRaycastHit(const QVector3D &rayOrigin, const QVector3D &rayDir,
                            bool &outIsHeadshot, float &outDistance) const
{
    if (!m_isActive || isDead()) return false;

    // Head Hitbox AABB (Generously sized for head/visor/horns from Y: 120 to 200, width: 90)
    QVector3D headMin(m_position.x() - 45.0f, m_position.y() + 120.0f, m_position.z() - 45.0f);
    QVector3D headMax(m_position.x() + 45.0f, m_position.y() + 200.0f, m_position.z() + 45.0f);

    float headDist = 0.0f;
    if (intersectRayAABB(rayOrigin, rayDir, headMin, headMax, headDist)) {
        outIsHeadshot = true;
        outDistance = headDist;
        return true;
    }

    // Body Hitbox AABB (Fully encloses torso, limbs, claws, weapons, and all rotation angles from Y: -15 to 150, width: 150)
    QVector3D bodyMin(m_position.x() - 75.0f, m_position.y() - 15.0f, m_position.z() - 75.0f);
    QVector3D bodyMax(m_position.x() + 75.0f, m_position.y() + 150.0f, m_position.z() + 75.0f);

    float bodyDist = 0.0f;
    if (intersectRayAABB(rayOrigin, rayDir, bodyMin, bodyMax, bodyDist)) {
        outIsHeadshot = false;
        outDistance = bodyDist;
        return true;
    }

    return false;
}

// ==================== COMBAT ====================

void Enemy::takeDamage(int amount, bool isHeadshot)
{
    if (!m_isActive || isDead() || amount <= 0) return;

    if (!m_hasAggro) {
        m_hasAggro = true;
        emit engagedChanged(true);
    }

    if (m_type == EnemyType::Sentinel && m_sentinelState == SentinelState::Guard) {
        m_sentinelState = SentinelState::Search;
        m_pathfindTimer = 0.0f;
    } else if (m_type == EnemyType::Drone && m_droneState == DroneState::Idle) {
        m_droneState = DroneState::Chase;
        m_pathfindTimer = 0.0f;
    }

    qDebug() << "[Enemy]" << (m_type == EnemyType::Drone ? "Drone" : "Sentinel")
             << "took" << amount << (isHeadshot ? "HEADSHOT" : "BODY") << "damage!";
    m_healthSystem->takeDamage(amount);
    emit damaged(amount, isHeadshot);
}

void Enemy::reset()
{
    m_position = QVector3D(0.0f, 0.0f, 0.0f);
    m_rotationY = 0.0f;
    m_healthSystem->setMaxHealth(m_maxHp);
    m_healthSystem->reset();
    m_droneState = DroneState::Idle;
    m_sentinelState = SentinelState::Guard;
    m_hasAggro = false;
    emit engagedChanged(false);
    m_attackTimer = 0.0f;
    m_pathfindTimer = 0.0f;
    m_aimTimer = 0.0f;
    m_searchTimer = 0.0f;
    m_isShooting = false;
    m_muzzleFlashTimer = 0.0f;
    m_bfsPath.clear();
    m_currentPathIndex = 0;
    m_preferredTargetId = -1;
    m_aggroPriorityTimer = 0.0f;
    m_remoteTargetPos = QVector3D(0.0f, 0.0f, 0.0f);
    m_remoteTargetRotY = 0.0f;
    m_hasRemoteTarget = false;
    m_currentPatrolIndex = 0;
    m_patrolWaypoints.clear();
    m_isLeashed = false;
    m_leashBounds = QRectF();
    m_isActive = false;

    emit positionChanged(m_position);
    emit rotationChanged(m_rotationY);
    emit stateChanged(state());
    emit isShootingChanged(false);
    emit activeChanged(false);
    emit visibleChanged();
}

void Enemy::respawn(const QVector3D &spawnPos)
{
    reset();
    m_position = spawnPos;
    m_spawnPosition = spawnPos;
    m_remoteTargetPos = spawnPos;
    m_isActive = true;

    emit positionChanged(m_position);
    emit activeChanged(true);
    emit visibleChanged();
    emit healthChanged(health());
    emit stateChanged(state());

    qDebug() << "[Enemy]" << (m_type == EnemyType::Drone ? "Drone" : "Sentinel")
             << "respawned at" << spawnPos << "HP:" << health();
}

void Enemy::syncRemoteState(const QVector3D &pos, float rotY, int hp, bool dead)
{
    bool wasActive = m_isActive;
    if (!m_isActive) {
        m_isActive = true;
        m_position = pos;
        m_remoteTargetPos = pos;
        m_rotationY = rotY;
        m_remoteTargetRotY = rotY;
        m_hasRemoteTarget = true;
        emit activeChanged(true);
        emit positionChanged(m_position);
        emit rotationChanged(m_rotationY);
        emit visibleChanged();
    } else {
        float dist = (pos - m_position).length();
        if (dist > 250.0f) {
            m_position = pos;
            m_rotationY = rotY;
            emit positionChanged(m_position);
            emit rotationChanged(m_rotationY);
        }
        m_remoteTargetPos = pos;
        m_remoteTargetRotY = rotY;
        m_hasRemoteTarget = true;
    }

    if (m_healthSystem) {
        bool wasDead = m_healthSystem->isDead();
        if (wasDead && !dead && hp > 0) {
            // Host recycled/respawned this enemy slot
            if (m_type == EnemyType::Drone) m_droneState = DroneState::Idle;
            else m_sentinelState = SentinelState::Guard;
            m_healthSystem->setHealth(hp);
            emit visibleChanged();
            emit stateChanged(state());
        } else {
            m_healthSystem->setHealth(dead ? 0 : hp);
            if (dead && !wasDead) {
                emit visibleChanged();
            }
        }
    }
    Q_UNUSED(wasActive);
}

void Enemy::syncRemoteExtended(const QVector3D &pos, float rotY, int hp, bool dead,
                               int stateVal, bool canShoot, bool isShooting)
{
    syncRemoteState(pos, rotY, hp, dead);
    setCanShoot(canShoot);

    if (isShooting && !m_isShooting) {
        triggerRemoteMuzzleFlash();
    }

    if (stateVal >= 0 && !dead) {
        EnemyState prev = state();
        EnemyState targetState = static_cast<EnemyState>(stateVal);
        if (m_type == EnemyType::Drone) {
            if (targetState == EnemyState::Idle) m_droneState = DroneState::Idle;
            else if (targetState == EnemyState::Chase) m_droneState = DroneState::Chase;
            else if (targetState == EnemyState::Attack) m_droneState = DroneState::Attack;
        } else {
            if (targetState == EnemyState::Guard) m_sentinelState = SentinelState::Guard;
            else if (targetState == EnemyState::Detect) m_sentinelState = SentinelState::Detect;
            else if (targetState == EnemyState::Aim) m_sentinelState = SentinelState::Aim;
            else if (targetState == EnemyState::Shoot) m_sentinelState = SentinelState::Shoot;
            else if (targetState == EnemyState::Search) m_sentinelState = SentinelState::Search;
        }
        if (state() != prev) {
            emit stateChanged(state());
        }
    }
}

void Enemy::triggerRemoteMuzzleFlash()
{
    m_isShooting = true;
    m_muzzleFlashTimer = 0.14f;
    emit isShootingChanged(true);
}

void Enemy::deactivateRemote()
{
    if (m_isActive) {
        m_isActive = false;
        m_hasRemoteTarget = false;
        emit activeChanged(false);
        emit visibleChanged();
    }
}

void Enemy::interpolateRemote(float deltaTime)
{
    if (!m_isActive || deltaTime <= 0.0f) return;

    if (m_muzzleFlashTimer > 0.0f) {
        m_muzzleFlashTimer -= deltaTime;
        if (m_muzzleFlashTimer <= 0.0f) {
            m_isShooting = false;
            emit isShootingChanged(false);
        }
    }

    if (!m_hasRemoteTarget || isDead()) return;

    float alpha = qBound(0.0f, deltaTime * 18.0f, 1.0f);
    QVector3D diff = m_remoteTargetPos - m_position;
    if (diff.lengthSquared() > 0.25f) {
        m_position += diff * alpha;
        emit positionChanged(m_position);
    }

    // Shortest-angle yaw interpolation
    float angleDiff = m_remoteTargetRotY - m_rotationY;
    while (angleDiff > 180.0f) angleDiff -= 360.0f;
    while (angleDiff < -180.0f) angleDiff += 360.0f;
    if (qAbs(angleDiff) > 0.2f) {
        m_rotationY += angleDiff * alpha;
        emit rotationChanged(m_rotationY);
    }
}
