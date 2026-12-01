#include "Player.h"
#include "GameConfig.h"
#include "GameWorld.h"
#include <QtMath>
#include <QDebug>
#include <QQuickWindow>
#include <QCursor>

Player::Player(QObject *parent)
    : QObject(parent)
    , m_world(nullptr)
    , m_healthSystem(new HealthSystem(GameConfig::MAX_PLAYER_HEALTH, this))
    , m_inventory(new Inventory(this))
    , m_position(250.0f, 0.0f, 1350.0f)
    , m_verticalVelocity(0.0f)
    , m_isGrounded(true)
    , m_yaw(0.0f)
    , m_pitch(0.0f)
    , m_currentEyeHeight(GameConfig::EYE_HEIGHT_STAND)
    , m_isCrouching(false)
    , m_isCrawling(false)
    , m_isSprinting(false)
    , m_moveForward(false)
    , m_moveBackward(false)
    , m_moveLeft(false)
    , m_moveRight(false)
    , m_isMoving(false)
    , m_hasHeavyWeapon(false)
    , m_hasShotgun(false)
    , m_currentWeaponIndex(0)
{
    // Re-emit HealthSystem events for QML bindings
    connect(m_healthSystem, &HealthSystem::healthChanged, this, &Player::healthChanged);
    connect(m_healthSystem, &HealthSystem::damageTaken, this, &Player::damageTaken);
    connect(m_healthSystem, &HealthSystem::healed, this, &Player::healed);
    connect(m_healthSystem, &HealthSystem::died, this, &Player::died);

    qDebug() << "[Player] Initialized at spawn position:" << m_position << "with HealthSystem & Inventory";
}

GameWorld* Player::world() const
{
    return m_world;
}

void Player::setWorld(GameWorld *world)
{
    if (m_world != world) {
        m_world = world;
        emit worldChanged();
    }
}

HealthSystem* Player::healthSystem() const
{
    return m_healthSystem;
}

Inventory* Player::inventory() const
{
    return m_inventory;
}

QVector3D Player::position() const
{
    return m_position;
}

void Player::setPosition(const QVector3D &pos)
{
    if (m_position != pos) {
        m_position = pos;
        emit positionChanged(m_position);
        emit cameraPositionChanged(cameraPosition());
    }
}

QVector3D Player::cameraPosition() const
{
    return QVector3D(m_position.x(), m_position.y() + m_currentEyeHeight, m_position.z());
}

QVector3D Player::eyePosition() const
{
    return cameraPosition();
}

QVector3D Player::lookDirection() const
{
    float yawRad = qDegreesToRadians(m_yaw);
    float pitchRad = qDegreesToRadians(m_pitch);
    return QVector3D(
        qSin(yawRad) * qCos(pitchRad),
        qSin(pitchRad),
        -qCos(yawRad) * qCos(pitchRad)
    );
}

QVector3D Player::cameraRotation() const
{
    // Qt Quick 3D Euler angles: Pitch (X-axis tilt), -Yaw (Y-axis turn), Roll (0)
    return QVector3D(m_pitch, -m_yaw, 0.0f);
}

float Player::yaw() const
{
    return m_yaw;
}

float Player::pitch() const
{
    return m_pitch;
}

int Player::health() const
{
    return m_healthSystem->health();
}

int Player::maxHealth() const
{
    return m_healthSystem->maxHealth();
}

bool Player::isDead() const
{
    return m_healthSystem->isDead();
}

bool Player::isCrouching() const
{
    return m_isCrouching;
}

bool Player::isCrawling() const
{
    return m_isCrawling;
}

bool Player::isSprinting() const
{
    return m_isSprinting;
}

bool Player::isGrounded() const
{
    return m_isGrounded;
}

bool Player::isMoving() const
{
    return m_isMoving;
}

void Player::setMoveInput(bool forward, bool backward, bool left, bool right)
{
    m_moveForward = forward;
    m_moveBackward = backward;
    m_moveLeft = left;
    m_moveRight = right;

    bool wasMoving = m_isMoving;
    m_isMoving = (m_moveForward || m_moveBackward || m_moveLeft || m_moveRight);
    if (wasMoving != m_isMoving) {
        emit movingChanged(m_isMoving);
    }
}

void Player::handleMouseMove(float deltaX, float deltaY)
{
    if (isDead()) return;

    // Apply mouse sensitivity
    m_yaw += deltaX * GameConfig::MOUSE_SENSITIVITY;
    m_pitch -= deltaY * GameConfig::MOUSE_SENSITIVITY;

    // Normalize yaw to [0, 360)
    if (m_yaw >= 360.0f) m_yaw -= 360.0f;
    if (m_yaw < 0.0f) m_yaw += 360.0f;

    // Clamp vertical pitch to prevent gimbal flip
    m_pitch = qBound(GameConfig::PITCH_LIMIT_MIN, m_pitch, GameConfig::PITCH_LIMIT_MAX);

    emit cameraRotationChanged(cameraRotation());
}

void Player::jump()
{
    if (m_isGrounded && !isDead()) {
        if (m_isCrawling) {
            setCrawl(false);
            if (m_isCrawling) return; // Blocked under low ceiling
        }
        if (m_isCrouching) {
            setCrouch(false);
            if (m_isCrouching) return;
        }

        m_verticalVelocity = GameConfig::PLAYER_JUMP_VELOCITY;
        m_isGrounded = false;
        emit groundedChanged(m_isGrounded);
    }
}

void Player::setCrouch(bool crouch)
{
    if (m_isCrouching == crouch) return;

    if (!crouch) {
        // Clearance check before standing
        if (m_world && m_world->levelManager()) {
            float curFloor = m_world->levelManager()->getFloorHeightAtWorldPos(m_position.x(), m_position.z());
            float curCeil = m_world->levelManager()->getCeilingHeightAtWorldPos(m_position.x(), m_position.z());
            if (curCeil - curFloor < GameConfig::EYE_HEIGHT_STAND + 20.0f) {
                return; // Low ceiling prevents standing
            }
        }
    } else {
        if (m_isSprinting) {
            setSprint(false);
        }
    }

    m_isCrouching = crouch;
    emit crouchChanged(m_isCrouching);
}

void Player::setCrawl(bool crawl)
{
    if (m_isCrawling == crawl) return;

    if (!crawl) {
        // Ceiling clearance check before uncrawling
        if (m_world && m_world->levelManager()) {
            float curFloor = m_world->levelManager()->getFloorHeightAtWorldPos(m_position.x(), m_position.z());
            float curCeil = m_world->levelManager()->getCeilingHeightAtWorldPos(m_position.x(), m_position.z());
            if (curCeil - curFloor < GameConfig::EYE_HEIGHT_CROUCH + 10.0f) {
                // Not even enough room to crouch, remain crawling
                return;
            }
            if (curCeil - curFloor < GameConfig::EYE_HEIGHT_STAND + 20.0f) {
                // Room to crouch but not stand: uncrawl into crouch
                m_isCrawling = false;
                emit crawlChanged(m_isCrawling);
                setCrouch(true);
                return;
            }
        }
        m_isCrawling = false;
        emit crawlChanged(m_isCrawling);
    } else {
        m_isCrawling = true;
        if (m_isSprinting) {
            setSprint(false);
        }
        emit crawlChanged(m_isCrawling);
    }
}

void Player::toggleCrawl()
{
    setCrawl(!m_isCrawling);
}

void Player::setSprint(bool sprint)
{
    if (sprint) {
        if (m_isCrawling) {
            setCrawl(false);
            if (m_isCrawling) return; // Uncrawl blocked by low ceiling
        }
        if (m_isCrouching) {
            setCrouch(false);
            if (m_isCrouching) return; // Uncrouch blocked by low ceiling
        }
    }

    if (m_isSprinting != sprint) {
        m_isSprinting = sprint;
        emit sprintChanged(m_isSprinting);
    }
}

void Player::setRotation(float yaw, float pitch)
{
    m_yaw = yaw;
    m_pitch = qBound(GameConfig::PITCH_LIMIT_MIN, pitch, GameConfig::PITCH_LIMIT_MAX);
    emit cameraRotationChanged(cameraRotation());
}

void Player::update(float deltaTime)
{
    if (isDead()) {
        return;
    }

    // Smooth crouch/crawl eye-height transition
    float targetEyeHeight = GameConfig::EYE_HEIGHT_STAND;
    if (m_isCrawling) {
        targetEyeHeight = GameConfig::EYE_HEIGHT_CRAWL;
    } else if (m_isCrouching) {
        targetEyeHeight = GameConfig::EYE_HEIGHT_CROUCH;
    }
    m_currentEyeHeight += (targetEyeHeight - m_currentEyeHeight) * qMin(1.0f, deltaTime * GameConfig::CROUCH_TRANSITION_SPEED);

    // Compute forward & right vectors based on camera yaw
    float yawRad = qDegreesToRadians(m_yaw);
    QVector3D forward(qSin(yawRad), 0.0f, -qCos(yawRad));
    QVector3D right(qCos(yawRad), 0.0f, qSin(yawRad));

    QVector3D wishDir(0.0f, 0.0f, 0.0f);
    if (m_moveForward) wishDir += forward;
    if (m_moveBackward) wishDir -= forward;
    if (m_moveRight) wishDir += right;
    if (m_moveLeft) wishDir -= right;

    if (!wishDir.isNull()) {
        wishDir.normalize();
    }

    // Determine current speed based on crawling, crouching, and sprinting state
    float currentSpeed = GameConfig::PLAYER_WALK_SPEED;
    if (m_isCrawling) {
        currentSpeed = GameConfig::PLAYER_CRAWL_SPEED;
    } else if (m_isCrouching) {
        currentSpeed = GameConfig::PLAYER_CROUCH_SPEED;
    } else if (m_isSprinting) {
        currentSpeed = GameConfig::PLAYER_SPRINT_SPEED;
    }
    QVector3D horizontalMovement = wishDir * currentSpeed * deltaTime;

    // Vertical physics (Gravity & Jump)
    if (!m_isGrounded) {
        m_verticalVelocity -= GameConfig::GRAVITY * deltaTime;
    }

    QVector3D intendedPos = m_position;
    intendedPos += horizontalMovement;
    intendedPos.setY(intendedPos.y() + m_verticalVelocity * deltaTime);

    // Dynamic Multi-Height Floor & Ceiling queries
    float curFloorY = 0.0f;
    if (m_world && m_world->levelManager()) {
        curFloorY = m_world->levelManager()->getFloorHeightAtWorldPos(m_position.x(), m_position.z());
    }
    float currentEffectiveY = std::max(m_position.y(), curFloorY);

    float floorY = 0.0f;
    float ceilY = 450.0f;
    if (m_world && m_world->levelManager()) {
        floorY = m_world->levelManager()->getFloorHeightAtWorldPos(intendedPos.x(), intendedPos.z());
        ceilY = m_world->levelManager()->getCeilingHeightAtWorldPos(intendedPos.x(), intendedPos.z());
    }

    // Step-up / Ledge climb restriction (max step-up height is 72.0f)
    // Prevents player from climbing 2m catwalks or high ledges unless using stairs/steps
    constexpr float MAX_STEP_HEIGHT = 72.0f;
    if (floorY - currentEffectiveY > MAX_STEP_HEIGHT) {
        // Test X and Z independently to allow smooth sliding along the ledge wall
        float floorX = m_world->levelManager()->getFloorHeightAtWorldPos(intendedPos.x(), m_position.z());
        if (floorX - currentEffectiveY > MAX_STEP_HEIGHT) {
            intendedPos.setX(m_position.x());
        }
        float floorZ = m_world->levelManager()->getFloorHeightAtWorldPos(m_position.x(), intendedPos.z());
        if (floorZ - currentEffectiveY > MAX_STEP_HEIGHT) {
            intendedPos.setZ(m_position.z());
        }
        floorY = m_world->levelManager()->getFloorHeightAtWorldPos(intendedPos.x(), intendedPos.z());
        if (floorY - currentEffectiveY > MAX_STEP_HEIGHT) {
            intendedPos.setX(m_position.x());
            intendedPos.setZ(m_position.z());
            floorY = curFloorY;
        }
    }

    // Floor collision
    if (intendedPos.y() <= floorY) {
        intendedPos.setY(floorY);
        m_verticalVelocity = 0.0f;
        if (!m_isGrounded) {
            m_isGrounded = true;
            emit groundedChanged(m_isGrounded);
        }
    } else {
        if (m_isGrounded && qAbs(intendedPos.y() - floorY) > 5.0f) {
            m_isGrounded = false;
            emit groundedChanged(m_isGrounded);
        }
    }

    // Ceiling head-bonk
    if (intendedPos.y() + targetEyeHeight >= ceilY) {
        intendedPos.setY(ceilY - targetEyeHeight);
        if (m_verticalVelocity > 0.0f) {
            m_verticalVelocity = 0.0f;
        }
    }

    // Collision resolution against arena walls, crates, and doors
    float colRadius = m_isCrawling ? GameConfig::CRAWL_COLLISION_RADIUS : 35.0f;
    if (m_world) {
        m_position = m_world->resolveCollision(m_position, intendedPos, colRadius);
    } else {
        m_position.setX(qBound(-GameConfig::BOUNDARY_LIMIT, intendedPos.x(), GameConfig::BOUNDARY_LIMIT));
        m_position.setY(intendedPos.y());
        m_position.setZ(qBound(-GameConfig::BOUNDARY_LIMIT, intendedPos.z(), GameConfig::BOUNDARY_LIMIT));
    }

    emit positionChanged(m_position);
    emit cameraPositionChanged(cameraPosition());
}

void Player::takeDamage(int amount)
{
    m_healthSystem->takeDamage(amount);
}

void Player::heal(int amount)
{
    m_healthSystem->heal(amount);
}

bool Player::useInventoryItem(int itemTypeIndex)
{
    if (itemTypeIndex == 0) return useFoodPack();
    if (itemTypeIndex == 1) return useBandage();
    if (itemTypeIndex == 2) return useMedkit();
    return false;
}

bool Player::useFoodPack()
{
    return m_inventory->useFoodPack(m_healthSystem);
}

bool Player::useBandage()
{
    return m_inventory->useBandage(m_healthSystem);
}

bool Player::useMedkit()
{
    return m_inventory->useMedkit(m_healthSystem);
}

void Player::reset()
{
    m_position = m_world ? m_world->spawnPosition() : QVector3D(0.0f, 0.0f, 150.0f);
    m_verticalVelocity = 0.0f;
    m_isGrounded = true;
    m_yaw = 0.0f;
    m_pitch = 0.0f;
    m_currentEyeHeight = GameConfig::EYE_HEIGHT_STAND;
    m_isCrouching = false;
    m_moveForward = false;
    m_moveBackward = false;
    m_moveLeft = false;
    m_moveRight = false;
    m_isMoving = false;

    m_healthSystem->reset();
    m_inventory->reset();
    m_hasHeavyWeapon = false;
    m_hasShotgun = false;
    m_currentWeaponIndex = 0;

    emit positionChanged(m_position);
    emit cameraPositionChanged(cameraPosition());
    emit cameraRotationChanged(cameraRotation());
    emit crouchChanged(m_isCrouching);
    emit groundedChanged(m_isGrounded);
    emit movingChanged(m_isMoving);
    emit hasHeavyWeaponChanged(false);
    emit hasShotgunChanged(false);
    emit currentWeaponIndexChanged(0);
}

bool Player::hasHeavyWeapon() const { return m_hasHeavyWeapon; }

void Player::setHasHeavyWeapon(bool has)
{
    if (m_hasHeavyWeapon != has) {
        m_hasHeavyWeapon = has;
        emit hasHeavyWeaponChanged(m_hasHeavyWeapon);
    }
}

bool Player::hasShotgun() const { return m_hasShotgun; }

void Player::setHasShotgun(bool has)
{
    if (m_hasShotgun != has) {
        m_hasShotgun = has;
        emit hasShotgunChanged(m_hasShotgun);
    }
}

int Player::currentWeaponIndex() const { return m_currentWeaponIndex; }

void Player::setCurrentWeaponIndex(int index)
{
    if (m_currentWeaponIndex != index) {
        m_currentWeaponIndex = index;
        emit currentWeaponIndexChanged(m_currentWeaponIndex);
    }
}

void Player::switchWeapon()
{
    QList<int> available = { 0 }; // Sniper is always slot 0
    if (m_hasHeavyWeapon) available.append(1);
    if (m_hasShotgun) available.append(2);

    if (available.size() <= 1) {
        m_currentWeaponIndex = 0;
        return;
    }

    int curIdx = available.indexOf(m_currentWeaponIndex);
    if (curIdx == -1) {
        m_currentWeaponIndex = available[0];
    } else {
        int nextIdx = (curIdx + 1) % available.size();
        m_currentWeaponIndex = available[nextIdx];
    }

    QString wName = (m_currentWeaponIndex == 0) ? QStringLiteral("Sniper Rifle")
                  : ((m_currentWeaponIndex == 1) ? QStringLiteral("Plasma Repeater")
                  : QStringLiteral("Shotgun"));
    qDebug() << "[Player] Switched active weapon to:" << wName << "(Index:" << m_currentWeaponIndex << ")";
    emit currentWeaponIndexChanged(m_currentWeaponIndex);
}

void Player::giveHeavyWeapon()
{
    if (!m_hasHeavyWeapon) {
        m_hasHeavyWeapon = true;
        m_currentWeaponIndex = 1; // Auto-equip on pickup
        qDebug() << "[Player] Acquired Heavy Weapon (Plasma Repeater)! Auto-equipped.";
        emit hasHeavyWeaponChanged(true);
        emit currentWeaponIndexChanged(m_currentWeaponIndex);
    }
}

void Player::giveShotgun()
{
    if (!m_hasShotgun) {
        m_hasShotgun = true;
        m_currentWeaponIndex = 2; // Auto-equip on pickup
        qDebug() << "[Player] Acquired Shotgun! Auto-equipped.";
        emit hasShotgunChanged(true);
        emit currentWeaponIndexChanged(m_currentWeaponIndex);
    }
}

void Player::centerCursor(QObject *windowObj)
{
    QQuickWindow *window = qobject_cast<QQuickWindow*>(windowObj);
    if (window) {
        QPoint centerLocal(window->width() / 2, window->height() / 2);
        QPoint centerGlobal = window->mapToGlobal(centerLocal);
        QCursor::setPos(centerGlobal);
    }
}
