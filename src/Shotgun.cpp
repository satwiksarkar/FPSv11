#include "Shotgun.h"
#include "BossArena.h"
#include "CoolingVent.h"
#include "LevelManager.h"
#include "GameConfig.h"
#include <QDebug>
#include <QtMath>

Shotgun::Shotgun(QObject *parent)
    : Weapon(QStringLiteral("Shotgun"),
             GameConfig::SHOTGUN_MAGAZINE_SIZE,   // 1 shell capacity
             GameConfig::SHOTGUN_RESERVE_AMMO,    // 6 reserve cartridges
             GameConfig::SHOTGUN_FIRE_COOLDOWN,   // 0.5s cycle cooldown
             GameConfig::SHOTGUN_RELOAD_TIME,     // 1.6s breach reload
             parent)
    , m_isAiming(false)
    , m_defaultFov(65.0f)
    , m_zoomedFov(52.0f)   // Tactical tight-choke aim
    , m_currentFov(65.0f)
    , m_fovTransitionSpeed(14.0f)
{
    m_reloadCommitRatio = 0.72f; // Single-shot breach shotgun commits ammo on shell insertion (1.15s / 1.6s)
    qDebug() << "[Shotgun] Initialized: 1-shot magazine, breach-loading single-shell reload. High damage:"
             << GameConfig::SHOTGUN_DAMAGE;
}

bool Shotgun::isAiming() const { return m_isAiming; }

void Shotgun::setAiming(bool aiming)
{
    if (m_isAiming != aiming) {
        m_isAiming = aiming;
        emit aimingChanged(m_isAiming);
    }
}

void Shotgun::toggleAim() { setAiming(!m_isAiming); }

float Shotgun::currentFov() const { return m_currentFov; }
float Shotgun::defaultFov() const { return m_defaultFov; }
float Shotgun::zoomedFov() const { return m_zoomedFov; }

void Shotgun::update(float deltaTime)
{
    Weapon::update(deltaTime);

    if (deltaTime <= 0.0f) return;

    // Smooth FOV interpolation when aiming down sights
    float targetFov = m_isAiming ? m_zoomedFov : m_defaultFov;
    if (qAbs(m_currentFov - targetFov) > 0.05f) {
        float factor = qBound(0.0f, m_fovTransitionSpeed * deltaTime, 1.0f);
        m_currentFov += (targetFov - m_currentFov) * factor;
        emit fovChanged(m_currentFov);
    }
}

Shotgun::HitType Shotgun::shootAll(const QVector3D &origin, const QVector3D &direction,
                                   GameWorld *world, EnemyManager *enemyManager,
                                   BossArena *bossArena)
{
    if (!fire()) {
        return HitType::Miss;
    }

    QVector3D normDir = direction.normalized();

    // 1. DDA raycast against walls / obstacles
    float wallHitDist = 1e9f;
    QVector3D wallHitPoint;
    bool hitWall = false;
    if (world) {
        hitWall = world->raycastDDA(origin, normDir, 3500.0f, wallHitDist, wallHitPoint);
    }

    // 2. Raycast against active enemies via EnemyManager
    bool isHeadshot = false;
    float enemyHitDist = 1e9f;
    Enemy *hitEnemy = nullptr;
    if (enemyManager) {
        hitEnemy = enemyManager->checkRayHitAll(origin, normDir, isHeadshot, enemyHitDist);
    }

    // 3. Raycast against Cooling Vents via BossArena
    float ventHitDist = 1e9f;
    CoolingVent *hitVent = nullptr;
    if (bossArena) {
        hitVent = bossArena->checkRayHitVents(origin, normDir, ventHitDist);
    }

    // 4. Raycast against Shootable Power Relays via LevelManager
    float relayHitDist = 1e9f;
    int hitRelayIndex = -1;
    if (world && world->levelManager()) {
        hitRelayIndex = world->levelManager()->checkRayHitRelays(origin, normDir, relayHitDist);
    }

    // Determine closest target
    float closestDist = wallHitDist;
    int closestType = hitWall ? 0 : -1; // 0 = Wall, 1 = Enemy, 2 = Vent, 3 = Relay

    if (hitEnemy && enemyHitDist < closestDist) {
        closestDist = enemyHitDist;
        closestType = 1;
    }
    if (hitVent && ventHitDist < closestDist) {
        closestDist = ventHitDist;
        closestType = 2;
    }
    if (hitRelayIndex >= 0 && relayHitDist < closestDist) {
        closestDist = relayHitDist;
        closestType = 3;
    }

    // Wall hit
    if (closestType == 0) {
        qDebug() << "[Shotgun] Blast hit WALL/OBSTACLE at distance:" << wallHitDist;
        emit shotFired(wallHitPoint, HitType::Wall);
        return HitType::Wall;
    }

    // Power Relay hit
    if (closestType == 3) {
        world->levelManager()->destroyRelay(hitRelayIndex);
        QVector3D hitPoint = origin + normDir * relayHitDist;
        qDebug() << "[Shotgun] Blast obliterated POWER RELAY" << hitRelayIndex;
        emit targetHit(hitPoint, HitType::CoolingVent);
        emit shotFired(hitPoint, HitType::CoolingVent);
        return HitType::CoolingVent;
    }

    // Enemy hit: Massive 220 damage! Guaranteed 1-shot kill on Sentinels (200 HP) and Drones (40 HP)
    if (closestType == 1 && hitEnemy) {
        int damage = GameConfig::SHOTGUN_DAMAGE;
        if (!enemyManager || enemyManager->isAuthoritative()) {
            hitEnemy->takeDamage(damage, isHeadshot);
        } else {
            enemyManager->reportClientHit(hitEnemy, damage, isHeadshot);
        }
        if (enemyManager) {
            enemyManager->setTargetEnemy(hitEnemy);
        }

        HitType hitType = isHeadshot ? HitType::EnemyHead : HitType::EnemyBody;
        QVector3D hitPoint = origin + normDir * enemyHitDist;

        qDebug() << "[Shotgun] Direct blast hit"
                 << (hitEnemy->enemyType() == Enemy::EnemyType::Drone ? "DRONE" : "SENTINEL")
                 << (isHeadshot ? "HEADSHOT!" : "BODY HIT")
                 << "Damage:" << damage << "HP left:" << hitEnemy->health();

        emit targetHit(hitPoint, hitType);
        emit shotFired(hitPoint, hitType);
        emit enemyHit(hitEnemy, isHeadshot, damage);
        return hitType;
    }

    // Cooling vent hit: Heavy destructive damage (150 HP)
    if (closestType == 2 && hitVent) {
        int damage = 150;
        hitVent->takeDamage(damage);

        QVector3D hitPoint = origin + normDir * ventHitDist;
        qDebug() << "[Shotgun] Blast hit COOLING VENT" << hitVent->ventIndex() << "Damage:" << damage;

        emit targetHit(hitPoint, HitType::CoolingVent);
        emit shotFired(hitPoint, HitType::CoolingVent);
        emit ventHit(hitVent, damage);
        return HitType::CoolingVent;
    }

    QVector3D missPoint = origin + normDir * 1500.0f;
    emit shotFired(missPoint, HitType::Miss);
    return HitType::Miss;
}
