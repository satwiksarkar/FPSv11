#ifndef SHOTGUN_H
#define SHOTGUN_H

#include "Weapon.h"
#include <QVector3D>
#include "GameWorld.h"
#include "Enemy.h"
#include "EnemyManager.h"
#include <QtQml/qqmlregistration.h>

class BossArena;
class CoolingVent;

/**
 * @brief The Shotgun class implements the high-damage, single-shot breach-loading shotgun.
 * 
 * Features:
 * - 1-round magazine capacity (automatically triggers single-shell reload after every shot).
 * - Massive damage (220 HP direct hit) capable of 1-shotting Sentinel robots (200 HP) and Drones (40 HP).
 * - Dedicated ammunition pool (shotgun cartridges).
 * - Multi-pellet visual spread and hitscan detection.
 */
class Shotgun : public Weapon
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool isAiming READ isAiming WRITE setAiming NOTIFY aimingChanged)
    Q_PROPERTY(float currentFov READ currentFov NOTIFY fovChanged)
    Q_PROPERTY(float defaultFov READ defaultFov CONSTANT)
    Q_PROPERTY(float zoomedFov READ zoomedFov CONSTANT)

public:
    enum class HitType {
        Miss,
        Wall,
        EnemyBody,
        EnemyHead,
        CoolingVent
    };
    Q_ENUM(HitType)

    explicit Shotgun(QObject *parent = nullptr);

    bool isAiming() const;
    Q_INVOKABLE void setAiming(bool aiming);
    Q_INVOKABLE void toggleAim();

    float currentFov() const;
    float defaultFov() const;
    float zoomedFov() const;

    void update(float deltaTime) override;

    /**
     * @brief High-damage single-shell shotgun blast against all active enemies, vents, and walls.
     */
    Q_INVOKABLE HitType shootAll(const QVector3D &origin, const QVector3D &direction,
                                 GameWorld *world, EnemyManager *enemyManager,
                                 BossArena *bossArena = nullptr);

signals:
    void aimingChanged(bool isAiming);
    void fovChanged(float currentFov);
    void targetHit(const QVector3D &hitPoint, HitType hitType);
    void shotFired(const QVector3D &hitPoint, HitType hitType);
    void enemyHit(Enemy *enemy, bool isHeadshot, int damage);
    void ventHit(CoolingVent *vent, int damage);

private:
    bool m_isAiming;
    float m_defaultFov;
    float m_zoomedFov;
    float m_currentFov;
    float m_fovTransitionSpeed;
};

#endif // SHOTGUN_H
