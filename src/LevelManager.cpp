#include "LevelManager.h"
#include "BossArena.h"
#include "PuzzleManager.h"
#include "GameConfig.h"
#include "CollisionSystem.h"
#include "EnemyManager.h"
#include "Enemy.h"
#include "Player.h"
#include <QtMath>
#include <QDebug>
#include <QRandomGenerator>
#include <algorithm>
#include <cmath>

LevelManager::LevelManager(QObject *parent)
    : QObject(parent)
    , m_currentLevel(1)
    , m_maxLevels(3)
    , m_exitTriggered(false)
    , m_exitDenyNotified(false)
    , m_loadingBayTriggered(false)
    , m_heavyWeaponCollected(false)
    , m_shotgunCollected(false)
    , m_playerCount(1)
    , m_level1Variant(1)
    , m_levelTime(0.0f)
    , m_gasLeakTriggerTime(1e9f)
    , m_gasLeakActive(false)
    , m_gasLeakResolved(true)
    , m_gasLeakTimeRemaining(9999.0f)
    , m_gasLeakRepairStage(3)
    , m_gasStationPos(3850.0f, 0.0f, 3150.0f)
    , m_gasLeakRoomName(QStringLiteral("GAS CONTROL ROOM"))
    , m_keyMasks{0, 0, 0, 0}
    , m_bossCompleted(false)
    , m_activeVentsRemaining(4)
{
    qDebug() << "[LevelManager] Initialized on Level" << m_currentLevel << ":" << currentLevelName();
}

int LevelManager::currentLevel() const
{
    return m_currentLevel;
}

int LevelManager::maxLevels() const
{
    return m_maxLevels;
}

QString LevelManager::currentLevelName() const
{
    return LevelData::getLevelName(m_currentLevel);
}

QString LevelManager::storyTitle() const
{
    return LevelData::getStoryTitle(m_currentLevel);
}

QString LevelManager::storyText() const
{
    return LevelData::getStoryText(m_currentLevel);
}

QVector3D LevelManager::spawnPosition() const
{
    return LevelData::getSpawnPoint(m_currentLevel, m_level1Variant);
}

QVector3D LevelManager::exitCenterPosition() const
{
    return LevelData::getExitCenterPosition(m_currentLevel, m_level1Variant);
}

int LevelManager::mapWidth() const
{
    return LevelData::getMapWidth(m_currentLevel, m_level1Variant);
}

int LevelManager::mapHeight() const
{
    return LevelData::getMapHeight(m_currentLevel, m_level1Variant);
}

float LevelManager::blockSize() const
{
    return GameConfig::BLOCK_SIZE;
}

bool LevelManager::isLoadingBayTriggered() const
{
    return m_loadingBayTriggered;
}

void LevelManager::loadLevel(int levelIndex, bool resetLevelKeys)
{
    m_exitTriggered = false;
    m_exitDenyNotified = false;
    m_loadingBayTriggered = false;
    m_consumedAmmoTiles.clear();
    m_triggeredTraps.clear();

    if (levelIndex == 1) {
        m_heavyWeaponCollected = false;
        m_shotgunCollected = false;
        m_consumedShotgunAmmo.clear();
        emit heavyWeaponCollectedChanged();
        emit shotgunCollectedChanged();
        emit shotgunAmmoBoxesChanged();

        m_level1Variant = (m_playerCount >= 3) ? 2 : 1;
        emit level1VariantChanged(m_level1Variant);

        float bs = GameConfig::BLOCK_SIZE;

        // Level 1: Shootable Power Relays & Laser Cage (Key 2: Shooting Gallery)
        m_powerRelays.clear();
        m_powerRelays.append({ QVector3D(3650.0f, 380.0f, 2750.0f), false, 35.0f });
        m_powerRelays.append({ QVector3D(4050.0f, 420.0f, 3050.0f), false, 35.0f });
        m_powerRelays.append({ QVector3D(3750.0f, 390.0f, 3350.0f), false, 35.0f });
        m_laserCageActive = true;
        emit laserCageChanged();
        emit relaysChanged();

        // Level 1: 4-Digit Environmental Code (Exit Elevator)
        m_k1Digit = QRandomGenerator::global()->bounded(10);
        m_k2Digit = QRandomGenerator::global()->bounded(10);
        m_k3Digit = QRandomGenerator::global()->bounded(10);
        m_k4Digit = QRandomGenerator::global()->bounded(10);
        m_overrideCode = QString("%1%2%3%4").arg(m_k1Digit).arg(m_k2Digit).arg(m_k3Digit).arg(m_k4Digit);
        m_overrideCodeSolved = false;
        m_keypadVisible = false;
        emit overrideCodeSolvedChanged();
        emit keypadVisibleChanged();

        // Level 1: Sprint-Triggered Corridor Sensors along Central Spine
        m_sprintSensors.clear();
        m_sprintSensors.append({ QVector3D(23.5f * bs, 10.0f, 36.5f * bs), 36.5f * bs, 0.0f, false });
        m_sprintSensors.append({ QVector3D(23.5f * bs, 10.0f, 25.5f * bs), 25.5f * bs, 0.0f, false });
        m_sprintSensors.append({ QVector3D(23.5f * bs, 10.0f, 15.5f * bs), 15.5f * bs, 0.0f, false });
        emit sprintSensorsChanged();

        // Level 1: Storage Room Ambush
        m_storageAmbushTriggered = false;
        emit storageAmbushTriggeredChanged();

        if (m_puzzleManager) {
            m_puzzleManager->setLevel1Variant(m_level1Variant);
        }
    }

    if (levelIndex > m_maxLevels) {
        clearDoors();
        clearKeys();
        qDebug() << "[LevelManager] All campaign levels completed! Triggering campaign victory.";
        m_currentLevel = m_maxLevels + 1;
        emit currentLevelChanged(m_currentLevel);
        emit storyChanged();
        emit missionProgressChanged();
        emit campaignWon();
        return;
    }

    m_currentLevel = qBound(1, levelIndex, m_maxLevels);
    if (resetLevelKeys) {
        m_keyMasks[m_currentLevel] = 0;
    }
    resetGasEmergency();

    if (m_currentLevel == 3) {
        m_bossCompleted = m_bossArena ? m_bossArena->isBossDefeated() : false;
        m_activeVentsRemaining = m_bossArena ? m_bossArena->activeVentsCount() : 4;
    } else if (m_currentLevel == 2) {
        m_shotgunCollected = false;
        m_consumedShotgunAmmo.clear();
        m_shotgunAmmoSpawns = LevelData::getLevel2ShotgunAmmoSpawns();
        emit shotgunCollectedChanged();
        emit shotgunAmmoBoxesChanged();
        m_bossCompleted = false;
        m_activeVentsRemaining = 0;
    } else {
        m_bossCompleted = false;
        m_activeVentsRemaining = 0;
    }

    rebuildDoorsForLevel(m_currentLevel);
    rebuildKeysForLevel(m_currentLevel);
    qDebug() << "[LevelManager] Loaded Level" << m_currentLevel << ":" << currentLevelName()
             << "| Access Keys:" << collectedKeysCount() << "/" << totalKeysRequired();

    // ==================== BFS REACHABILITY CHECK AT LOAD TIME ====================
    QString reachabilityLog;
    bool isReachable = LevelData::checkReachability(m_currentLevel, reachabilityLog, m_level1Variant);
    if (!isReachable) {
        qWarning() << "[LevelManager] CRITICAL WARNING: Exit tile is NOT reachable from spawn!" << reachabilityLog;
    } else {
        qDebug() << "[LevelManager] Reachability verified:" << reachabilityLog;
    }

    emit missionKeysChanged(m_currentLevel, collectedKeysCount(), collectedKeysMask());
    emit missionProgressChanged();
    emit currentLevelChanged(m_currentLevel);
    emit storyChanged();
    emit levelLoaded(m_currentLevel);
}

void LevelManager::advanceLevel()
{
    loadLevel(m_currentLevel + 1);
}

void LevelManager::resetToFirstLevel()
{
    loadLevel(1);
}

int LevelManager::getTile(int row, int col) const
{
    return LevelData::getTile(m_currentLevel, row, col, m_level1Variant);
}

int LevelManager::getTileAtWorldPos(float x, float z) const
{
    int col = qFloor(x / GameConfig::BLOCK_SIZE);
    int row = qFloor(z / GameConfig::BLOCK_SIZE);
    return getTile(row, col);
}

QByteArray LevelManager::getMapData() const
{
    int w = mapWidth();
    int h = mapHeight();
    QByteArray bytes;
    bytes.resize(w * h);
    for (int r = 0; r < h; ++r) {
        for (int c = 0; c < w; ++c) {
            bytes[r * w + c] = static_cast<char>(getTile(r, c));
        }
    }
    return bytes;
}

bool LevelManager::isStaticSolidTile(int row, int col) const
{
    int tile = getTile(row, col);
    return (tile == TileCode::Wall ||
            tile == TileCode::Crate ||
            tile == TileCode::CoreWall ||
            tile == TileCode::DoorPocket);
}

bool LevelManager::isSolidTile(int row, int col) const
{
    if (isStaticSolidTile(row, col)) {
        return true;
    }

    if (Door *door = doorAtTile(row, col)) {
        return door->isBlocking();
    }

    // Any TileCode::Door without an explicit Door instance defaults to solid/closed
    if (getTile(row, col) == TileCode::Door) {
        return true;
    }

    return false;
}

bool LevelManager::isDoorTile(int row, int col) const
{
    if (getTile(row, col) == TileCode::Door) return true;
    if (doorAtTile(row, col) != nullptr) return true;
    return false;
}

bool LevelManager::isInStorageRoom(const QVector3D &pos) const
{
    if (m_currentLevel != 1) return false;
    return (pos.x() >= 1650.0f && pos.x() <= 3150.0f &&
            pos.z() >= 550.0f && pos.z() <= 1450.0f);
}

bool LevelManager::isInSameRoom(const QVector3D &posA, const QVector3D &posB) const
{
    float bs = GameConfig::BLOCK_SIZE;
    int mapW = this->mapWidth();
    int mapH = this->mapHeight();

    int startCol = qFloor(posA.x() / bs);
    int startRow = qFloor(posA.z() / bs);
    int endCol = qFloor(posB.x() / bs);
    int endRow = qFloor(posB.z() / bs);

    if (startCol < 0 || startCol >= mapW || startRow < 0 || startRow >= mapH) return false;
    if (endCol < 0 || endCol >= mapW || endRow < 0 || endRow >= mapH) return false;

    if (startCol == endCol && startRow == endRow) return true;

    // Specific room fast checks for Level 1:
    if (m_currentLevel == 1) {
        // 1. Storage Room: rows 6..13, cols 17..30
        bool aInStorage = (startRow >= 6 && startRow <= 13 && startCol >= 17 && startCol <= 30);
        bool bInStorage = (endRow >= 6 && endRow <= 13 && endCol >= 17 && endCol <= 30);
        if (aInStorage && bInStorage) return true;
        if (aInStorage != bInStorage) return false;

        // 2. Key 1 Sphinx Vault: rows 27..36, cols 5..15
        bool aInK1 = (startRow >= 27 && startRow <= 36 && startCol >= 5 && startCol <= 15);
        bool bInK1 = (endRow >= 27 && endRow <= 36 && endCol >= 5 && endCol <= 15);
        if (aInK1 && bInK1) return true;
        if (aInK1 != bInK1) return false;

        // 3. Key 2 Shooting Gallery / Laser Cage: rows 27..36, cols 32..42
        bool aInK2 = (startRow >= 27 && startRow <= 36 && startCol >= 32 && startCol <= 42);
        bool bInK2 = (endRow >= 27 && endRow <= 36 && endCol >= 32 && endCol <= 42);
        if (aInK2 && bInK2) return true;
        if (aInK2 != bInK2) return false;

        // 4. Key 3 Sentinel Patrol Alcove: rows 6..17, cols 5..15
        bool aInK3 = (startRow >= 6 && startRow <= 17 && startCol >= 5 && startCol <= 15);
        bool bInK3 = (endRow >= 6 && endRow <= 17 && endCol >= 5 && endCol <= 15);
        if (aInK3 && bInK3) return true;
        if (aInK3 != bInK3) return false;

        // 5. Key 4 Mixed Vault: rows 6..17, cols 32..42
        bool aInK4 = (startRow >= 6 && startRow <= 17 && startCol >= 32 && startCol <= 42);
        bool bInK4 = (endRow >= 6 && endRow <= 17 && endCol >= 32 && endCol <= 42);
        if (aInK4 && bInK4) return true;
        if (aInK4 != bInK4) return false;

        // 6. Spawn Room: rows 40..44, cols 21..25
        bool aInSpawn = (startRow >= 40 && startRow <= 44 && startCol >= 21 && startCol <= 25);
        bool bInSpawn = (endRow >= 40 && endRow <= 44 && endCol >= 21 && endCol <= 25);
        if (aInSpawn && bInSpawn) return true;
        if (aInSpawn != bInSpawn) return false;
    }

    // Distance threshold: rooms are at most 25 tiles across
    int manhattan = qAbs(startCol - endCol) + qAbs(startRow - endRow);
    if (manhattan > 25) return false;

    // General BFS flood fill: explore through non-solid floor tiles without crossing door tiles
    int totalCells = mapW * mapH;
    static std::vector<uint32_t> s_roomVisited;
    static uint32_t s_roomVisitToken = 0;
    static std::vector<int> s_roomQueue;

    if (static_cast<int>(s_roomVisited.size()) < totalCells) {
        s_roomVisited.resize(totalCells, 0);
        s_roomQueue.resize(totalCells, 0);
    }

    s_roomVisitToken++;
    if (s_roomVisitToken == 0) {
        std::fill(s_roomVisited.begin(), s_roomVisited.end(), 0);
        s_roomVisitToken = 1;
    }

    int startIdx = startRow * mapW + startCol;
    int endIdx = endRow * mapW + endCol;

    int qHead = 0;
    int qTail = 0;
    s_roomQueue[qTail++] = startIdx;
    s_roomVisited[startIdx] = s_roomVisitToken;

    const int dRow[4] = {-1, 1, 0, 0};
    const int dCol[4] = {0, 0, -1, 1};

    while (qHead < qTail) {
        int cur = s_roomQueue[qHead++];
        if (cur == endIdx) {
            return true;
        }

        int curRow = cur / mapW;
        int curCol = cur % mapW;

        for (int i = 0; i < 4; ++i) {
            int nr = curRow + dRow[i];
            int nc = curCol + dCol[i];
            if (nr < 0 || nr >= mapH || nc < 0 || nc >= mapW) continue;

            int nIdx = nr * mapW + nc;
            if (s_roomVisited[nIdx] == s_roomVisitToken) continue;

            // Stop at walls
            if (isStaticSolidTile(nr, nc)) continue;
            // Stop at doors (doorways separate rooms)
            if (isDoorTile(nr, nc)) continue;

            s_roomVisited[nIdx] = s_roomVisitToken;
            s_roomQueue[qTail++] = nIdx;
        }
    }

    return false;
}

bool LevelManager::checkExitReached(const QVector3D &playerPos, bool playerAlive)
{
    if (m_exitTriggered || !playerAlive) {
        return false;
    }

    int exitTileCode = LevelData::getExitTileCode(m_currentLevel);
    if (exitTileCode <= 0) {
        return false;
    }

    int tileAtPlayer = getTileAtWorldPos(playerPos.x(), playerPos.z());
    if (tileAtPlayer != exitTileCode) {
        m_exitDenyNotified = false;
        return false;
    }

    // Defensive extraction gate: never permit level transition or victory if Day 2 requirements are incomplete
    if (!isExtractionAvailable()) {
        if (!m_exitDenyNotified) {
            m_exitDenyNotified = true;
            QString msg;
            if (m_currentLevel == 1 && m_puzzleManager && !m_puzzleManager->isPowerSolved()) {
                msg = QStringLiteral("[POWER FAILURE] REPAIR ELECTRICAL WIRING IN SECTOR K4 TO ENERGIZE ELEVATOR");
            } else if (m_currentLevel == 3) {
                msg = QStringLiteral("[LOCKED] NEED 4 KEYS (%1/4) & OVERLOAD CORE (%2 VENTS LEFT)")
                          .arg(collectedKeysCount())
                          .arg(m_activeVentsRemaining);
            } else {
                msg = QStringLiteral("[LOCKED] NEED ALL 4 ACCESS KEYS (%1/4)").arg(collectedKeysCount());
            }
            emit doorInteractionFeedback(msg, QStringLiteral("#e74c3c"));
        }
        return false;
    }

    m_exitTriggered = true;
    qDebug() << "[LevelManager] Player entered exit tile" << exitTileCode << "at" << playerPos;
    emit exitReached(m_currentLevel + 1);
    return true;
}

bool LevelManager::consumeAmmoTile(float x, float z)
{
    float radius = 85.0f;
    for (float dx = -radius; dx <= radius; dx += 42.0f) {
        for (float dz = -radius; dz <= radius; dz += 42.0f) {
            int col = qFloor((x + dx) / GameConfig::BLOCK_SIZE);
            int row = qFloor((z + dz) / GameConfig::BLOCK_SIZE);
            if (row < 0 || row >= mapHeight() || col < 0 || col >= mapWidth()) continue;

            if (getTile(row, col) == TileCode::AmmoPickup) {
                int key = row * mapWidth() + col;
                if (!m_consumedAmmoTiles.contains(key)) {
                    m_consumedAmmoTiles.insert(key);
                    QVector3D tilePos((col + 0.5f) * GameConfig::BLOCK_SIZE, 0.0f, (row + 0.5f) * GameConfig::BLOCK_SIZE);
                    emit ammoTileCollected(tilePos);
                    emit ammoTileKeyCollected(key);
                    qDebug() << "[LevelManager] Ammo pickup tile collected at (" << row << "," << col << ")";
                    return true;
                }
            }
        }
    }
    return false;
}

void LevelManager::markAmmoTileConsumed(int tileKey)
{
    if (tileKey >= 0 && !m_consumedAmmoTiles.contains(tileKey)) {
        m_consumedAmmoTiles.insert(tileKey);
        int mapW = qMax(1, mapWidth());
        int row = tileKey / mapW;
        int col = tileKey % mapW;
        QVector3D tilePos((col + 0.5f) * GameConfig::BLOCK_SIZE, 0.0f, (row + 0.5f) * GameConfig::BLOCK_SIZE);
        emit ammoTileCollected(tilePos);
    }
}

QVariantList LevelManager::consumedAmmoTiles() const
{
    QVariantList list;
    for (int k : m_consumedAmmoTiles) {
        list.append(k);
    }
    return list;
}

bool LevelManager::isAmmoTileConsumed(int row, int col) const
{
    int key = row * mapWidth() + col;
    return m_consumedAmmoTiles.contains(key);
}

bool LevelManager::isInLoadingBay(float x, float z) const
{
    if (m_currentLevel != 1) return false;

    int col = qFloor(x / GameConfig::BLOCK_SIZE);
    int row = qFloor(z / GameConfig::BLOCK_SIZE);

    // Level 1 Cargo Warehouse (Loading Bay) is at rows 4 to 22, cols 4 to 25
    return (row >= 4 && row <= 22 && col >= 4 && col <= 25);
}

bool LevelManager::triggerLoadingBay()
{
    if (m_loadingBayTriggered) return false;
    m_loadingBayTriggered = true;
    emit loadingBayTriggeredChanged();
    qDebug() << "[LevelManager] Level 1 Loading Bay combat encounter triggered!";
    return true;
}

int LevelManager::corridorDroneSpawnCount() const
{
    if (m_currentLevel == 1) {
        return LevelData::getLevel1CorridorDroneSpawns(m_level1Variant).size();
    }
    return 1;
}

QVector3D LevelManager::corridorDroneSpawn(int index) const
{
    if (m_currentLevel == 1) {
        auto list = LevelData::getLevel1CorridorDroneSpawns(m_level1Variant);
        if (index >= 0 && index < list.size()) {
            return list[index];
        }
    }
    return QVector3D(850.0f, 0.0f, 550.0f);
}

int LevelManager::loadingBayDroneSpawnCount() const
{
    if (m_currentLevel == 1) {
        return LevelData::getLevel1LoadingBayDroneSpawns(m_level1Variant).size();
    }
    return 0;
}

QVector3D LevelManager::loadingBayDroneSpawn(int index) const
{
    if (m_currentLevel == 1) {
        auto list = LevelData::getLevel1LoadingBayDroneSpawns(m_level1Variant);
        if (index >= 0 && index < list.size()) {
            return list[index];
        }
    }
    return QVector3D(2150.0f, 0.0f, 1050.0f);
}

bool LevelManager::isHeavyWeaponCollected() const
{
    return m_heavyWeaponCollected;
}

QVector3D LevelManager::heavyWeaponSpawnPosition() const
{
    return LevelData::getLevel2HeavyWeaponSpawn();
}

bool LevelManager::consumeHeavyWeaponTile(float x, float z)
{
    if (m_currentLevel != 2 || m_heavyWeaponCollected) {
        return false;
    }

    int col = qFloor(x / GameConfig::BLOCK_SIZE);
    int row = qFloor(z / GameConfig::BLOCK_SIZE);

    for (int dr = -1; dr <= 1; ++dr) {
        for (int dc = -1; dc <= 1; ++dc) {
            int tile = getTile(row + dr, col + dc);
            if (tile == TileCode::HeavyWeaponPickup) {
                m_heavyWeaponCollected = true;
                emit heavyWeaponCollectedChanged();
                emit heavyWeaponCollected();
                qDebug() << "[LevelManager] Heavy Weapon (Plasma Repeater) collected at (" << (row + dr) << "," << (col + dc) << ")!";
                return true;
            }
        }
    }

    return false;
}

void LevelManager::setHeavyWeaponCollected(bool collected)
{
    if (m_heavyWeaponCollected != collected) {
        m_heavyWeaponCollected = collected;
        emit heavyWeaponCollectedChanged();
    }
}

bool LevelManager::isShotgunCollected() const
{
    return m_shotgunCollected;
}

void LevelManager::setShotgunCollected(bool collected)
{
    if (m_shotgunCollected != collected) {
        m_shotgunCollected = collected;
        emit shotgunCollectedChanged();
    }
}

QVector3D LevelManager::shotgunSpawnPosition() const
{
    return LevelData::getLevel2ShotgunSpawn();
}

QVariantList LevelManager::shotgunAmmoBoxes() const
{
    QVariantList list;
    if (m_currentLevel != 2) return list;

    for (int i = 0; i < m_shotgunAmmoSpawns.size(); ++i) {
        if (!m_consumedShotgunAmmo.contains(i)) {
            QVariantMap m;
            m[QStringLiteral("index")] = i;
            m[QStringLiteral("x")] = m_shotgunAmmoSpawns[i].x();
            m[QStringLiteral("y")] = m_shotgunAmmoSpawns[i].y();
            m[QStringLiteral("z")] = m_shotgunAmmoSpawns[i].z();
            list.append(m);
        }
    }
    return list;
}

bool LevelManager::consumeShotgunTile(float x, float z)
{
    if (m_currentLevel != 2 || m_shotgunCollected) {
        return false;
    }

    QVector3D spawnPos = shotgunSpawnPosition();
    float dx = x - spawnPos.x();
    float dz = z - spawnPos.z();
    if ((dx * dx + dz * dz) <= (80.0f * 80.0f)) {
        m_shotgunCollected = true;
        emit shotgunCollectedChanged();
        qDebug() << "[LevelManager] Shotgun collected at" << spawnPos;
        return true;
    }
    return false;
}

int LevelManager::consumeShotgunAmmoTile(float x, float z)
{
    if (m_currentLevel != 2) return -1;

    for (int i = 0; i < m_shotgunAmmoSpawns.size(); ++i) {
        if (m_consumedShotgunAmmo.contains(i)) continue;

        float dx = x - m_shotgunAmmoSpawns[i].x();
        float dz = z - m_shotgunAmmoSpawns[i].z();
        if ((dx * dx + dz * dz) <= (80.0f * 80.0f)) {
            m_consumedShotgunAmmo.insert(i);
            emit shotgunAmmoBoxesChanged();
            qDebug() << "[LevelManager] Shotgun Cartridges box" << i << "collected at" << m_shotgunAmmoSpawns[i];
            return i;
        }
    }
    return -1;
}

bool LevelManager::isShotgunAmmoCollected(int index) const
{
    return m_consumedShotgunAmmo.contains(index);
}

void LevelManager::markShotgunAmmoConsumed(int index)
{
    if (index >= 0 && !m_consumedShotgunAmmo.contains(index)) {
        m_consumedShotgunAmmo.insert(index);
        emit shotgunAmmoBoxesChanged();
    }
}

QVariantList LevelManager::consumedShotgunAmmoList() const
{
    QVariantList list;
    for (int idx : m_consumedShotgunAmmo) {
        list.append(idx);
    }
    return list;
}

bool LevelManager::checkTriggerTrap(const QVector3D &playerPos, float playerYaw)
{
    if (m_currentLevel != 2) {
        return false;
    }

    int col = qFloor(playerPos.x() / GameConfig::BLOCK_SIZE);
    int row = qFloor(playerPos.z() / GameConfig::BLOCK_SIZE);

    int tile = getTile(row, col);
    if (tile != TileCode::TriggerTrap) {
        return false;
    }

    int key = row * mapWidth() + col;
    if (m_triggeredTraps.contains(key)) {
        return false;
    }

    m_triggeredTraps.insert(key);
    qDebug() << "[LevelManager] Trap triggered at tile (" << row << "," << col << ")! Searching spawn behind player...";

    // Behind player = opposite of camera forward vector
    float yawRad = qDegreesToRadians(playerYaw);
    QVector3D backVec(-qSin(yawRad), 0.0f, qCos(yawRad));

    const int testDists[5] = {10, 11, 12, 9, 8};
    QVector3D spawnPos;
    bool found = false;

    for (int d : testDists) {
        float testX = playerPos.x() + backVec.x() * (d * GameConfig::BLOCK_SIZE);
        float testZ = playerPos.z() + backVec.z() * (d * GameConfig::BLOCK_SIZE);
        int tCol = qFloor(testX / GameConfig::BLOCK_SIZE);
        int tRow = qFloor(testZ / GameConfig::BLOCK_SIZE);

        if (tRow >= 0 && tRow < mapHeight() && tCol >= 0 && tCol < mapWidth()) {
            if (!isSolidTile(tRow, tCol)) {
                spawnPos = QVector3D((tCol + 0.5f) * GameConfig::BLOCK_SIZE, 0.0f, (tRow + 0.5f) * GameConfig::BLOCK_SIZE);
                found = true;
                break;
            }
        }
    }

    if (!found) {
        float testX = playerPos.x() + backVec.x() * (8 * GameConfig::BLOCK_SIZE);
        float testZ = playerPos.z() + backVec.z() * (8 * GameConfig::BLOCK_SIZE);
        int baseCol = qFloor(testX / GameConfig::BLOCK_SIZE);
        int baseRow = qFloor(testZ / GameConfig::BLOCK_SIZE);

        for (int dr = -2; dr <= 2 && !found; ++dr) {
            for (int dc = -2; dc <= 2 && !found; ++dc) {
                int r = baseRow + dr;
                int c = baseCol + dc;
                if (r >= 0 && r < mapHeight() && c >= 0 && c < mapWidth()) {
                    if (!isSolidTile(r, c)) {
                        spawnPos = QVector3D((c + 0.5f) * GameConfig::BLOCK_SIZE, 0.0f, (r + 0.5f) * GameConfig::BLOCK_SIZE);
                        found = true;
                    }
                }
            }
        }
    }

    if (found) {
        // Alternate between Sentinel (1) and Drone (0)
        int enemyType = (m_triggeredTraps.size() % 2 == 1) ? 1 : 0;
        qDebug() << "[LevelManager] Trap ambusher spawned at" << spawnPos << "type:" << (enemyType == 1 ? "Sentinel" : "Drone");
        emit trapTriggered(spawnPos, enemyType);
        return true;
    }

    return false;
}

int LevelManager::sentinelSpawnCount() const
{
    if (m_currentLevel == 2) {
        return LevelData::getLevel2SentinelSpawns().size();
    } else if (m_currentLevel == 3) {
        return LevelData::getLevel3SentinelSpawns().size();
    }
    return 0;
}

QVector3D LevelManager::sentinelSpawn(int index) const
{
    if (m_currentLevel == 2) {
        auto list = LevelData::getLevel2SentinelSpawns();
        if (index >= 0 && index < list.size()) {
            return list[index];
        }
    } else if (m_currentLevel == 3) {
        auto list = LevelData::getLevel3SentinelSpawns();
        if (index >= 0 && index < list.size()) {
            return list[index];
        }
    }
    return QVector3D(0.0f, 0.0f, 0.0f);
}

int LevelManager::droneSpawnCount() const
{
    if (m_currentLevel == 2) {
        return LevelData::getLevel2DroneSpawns().size();
    } else if (m_currentLevel == 3) {
        return LevelData::getLevel3DroneSpawns().size();
    }
    return 0;
}

QVector3D LevelManager::droneSpawn(int index) const
{
    if (m_currentLevel == 2) {
        auto list = LevelData::getLevel2DroneSpawns();
        if (index >= 0 && index < list.size()) {
            return list[index];
        }
    } else if (m_currentLevel == 3) {
        auto list = LevelData::getLevel3DroneSpawns();
        if (index >= 0 && index < list.size()) {
            return list[index];
        }
    }
    return QVector3D(0.0f, 0.0f, 0.0f);
}

// ==================== DOOR SYSTEM (DAY 1) ====================

QVariantList LevelManager::doors() const
{
    QVariantList list;
    list.reserve(m_doors.size());
    for (Door *door : m_doors) {
        list.append(QVariant::fromValue(door));
    }
    return list;
}

Door* LevelManager::targetDoor() const
{
    return m_targetDoor.data();
}

QString LevelManager::interactionPrompt() const
{
    return m_interactionPrompt;
}

int LevelManager::doorCount() const
{
    return m_doors.size();
}

Door* LevelManager::doorAt(int index) const
{
    if (index >= 0 && index < m_doors.size()) {
        return m_doors[index];
    }
    return nullptr;
}

Door* LevelManager::doorAtTile(int row, int col) const
{
    if (row < 0 || row >= mapHeight() || col < 0 || col >= mapWidth()) {
        return nullptr;
    }
    int key = row * mapWidth() + col;
    return m_doorTileLookup.value(key, nullptr);
}

Door* LevelManager::addDoor(int row,
                            int col,
                            float axis,
                            int doorType,
                            int requiredKeyIndex,
                            int requiredKeyCount,
                            int requiredKeyMask,
                            bool requiresBossDefeated,
                            const QString &label)
{
    if (row < 0 || row >= mapHeight() || col < 0 || col >= mapWidth()) {
        qWarning() << "[LevelManager] Ignoring out-of-bounds door at (" << row << "," << col << ")";
        return nullptr;
    }

    int tileKey = row * mapWidth() + col;
    if (m_doorTileLookup.contains(tileKey)) {
        return m_doorTileLookup.value(tileKey);
    }

    Door *door = new Door(this);
    int id = m_doors.size() + 1;
    Door::DoorType typeEnum = static_cast<Door::DoorType>(qBound(0, doorType, 3));
    door->configure(id,
                    row,
                    col,
                    axis,
                    typeEnum,
                    requiredKeyIndex,
                    requiredKeyCount,
                    requiredKeyMask,
                    requiresBossDefeated,
                    label);

    connect(door, &Door::doorAnimationStarted, this, [this](bool opening) {
        Q_UNUSED(opening);
        emit doorTriggered();
    });

    connect(door, &Door::doorObstructed, this, [this](bool midCloseReversal) {
        if (midCloseReversal) {
            emit doorInteractionFeedback(QStringLiteral("DOOR OBSTRUCTED — REOPENING"), QStringLiteral("#e67e22"));
        }
    });

    m_doors.append(door);
    m_doorTileLookup.insert(tileKey, door);
    emit doorsChanged();
    return door;
}

void LevelManager::clearDoors()
{
    if (!m_targetDoor.isNull()) {
        m_targetDoor.clear();
        emit targetDoorChanged();
    }
    if (!m_interactionPrompt.isEmpty()) {
        m_interactionPrompt.clear();
        emit interactionPromptChanged();
    }

    m_doorTileLookup.clear();
    if (!m_doors.isEmpty()) {
        QList<Door*> oldDoors = m_doors;
        m_doors.clear();
        for (Door *door : oldDoors) {
            if (door) {
                door->deleteLater();
            }
        }
        emit doorsChanged();
    }
}

void LevelManager::rebuildDoorsForLevel(int level)
{
    clearDoors();

    const QList<DoorDef> defs = LevelData::getLevelDoors(level, m_level1Variant);
    for (const DoorDef &def : defs) {
        Door *door = addDoor(def.row,
                             def.col,
                             def.axis,
                             def.doorType,
                             def.requiredKeyIndex,
                             def.requiredKeyCount,
                             def.requiredKeyMask,
                             def.requiresBossDefeated,
                             def.label);
        if (door) {
            Q_UNUSED(door);
        }
    }
}

bool LevelManager::isDoorTileObstructed(const Door *door,
                                        const QVector3D &playerPos,
                                        EnemyManager *enemyManager) const
{
    if (!door || door->row() < 0 || door->col() < 0) {
        return false;
    }

    const float bs = GameConfig::BLOCK_SIZE;
    const float bMinX = door->col() * bs;
    const float bMaxX = (door->col() + 1) * bs;
    const float bMinZ = door->row() * bs;
    const float bMaxZ = (door->row() + 1) * bs;

    // Entity radius (35.0) + small buffer (4.0) keeps entities clear of the closing door leaf plane
    const float checkRadius = 39.0f;
    const float checkRadiusSq = checkRadius * checkRadius;

    auto overlapsDoor = [&](const QVector3D &pos) -> bool {
        float cX = std::clamp(pos.x(), bMinX, bMaxX);
        float cZ = std::clamp(pos.z(), bMinZ, bMaxZ);
        float dx = pos.x() - cX;
        float dz = pos.z() - cZ;
        return (dx * dx + dz * dz) < checkRadiusSq;
    };

    if (overlapsDoor(playerPos)) {
        return true;
    }

    if (enemyManager) {
        int count = enemyManager->poolSize();
        for (int i = 0; i < count; ++i) {
            Enemy *enemy = enemyManager->enemyAt(i);
            if (enemy && enemy->isActive() && !enemy->isDead()) {
                if (overlapsDoor(enemy->position())) {
                    return true;
                }
            }
        }
    }

    return false;
}

bool LevelManager::isRayOccludedBefore(const QVector3D &origin,
                                       const QVector3D &normDir,
                                       float targetDist,
                                       CollisionSystem *collisionSystem) const
{
    Q_UNUSED(collisionSystem);
    if (normDir.isNull() || targetDist <= 0.5f) {
        return false;
    }

    const float maxCheckDist = targetDist - 0.5f;
    const float bs = GameConfig::BLOCK_SIZE;
    const int mapW = mapWidth();
    const int mapH = mapHeight();
    const float wallHeight = (m_currentLevel == 3) ? (GameConfig::WALL_HEIGHT * 2.0f) : GameConfig::WALL_HEIGHT;

    int col = qFloor(origin.x() / bs);
    int row = qFloor(origin.z() / bs);

    const int stepX = (normDir.x() >= 0.0f) ? 1 : -1;
    const int stepZ = (normDir.z() >= 0.0f) ? 1 : -1;

    const float dx = normDir.x();
    const float dz = normDir.z();
    const float tDeltaX = (std::abs(dx) > 1e-6f) ? std::abs(bs / dx) : 1e9f;
    const float tDeltaZ = (std::abs(dz) > 1e-6f) ? std::abs(bs / dz) : 1e9f;

    const float nextBoundaryX = (stepX > 0) ? (col + 1) * bs : col * bs;
    const float nextBoundaryZ = (stepZ > 0) ? (row + 1) * bs : row * bs;
    float tMaxX = (std::abs(dx) > 1e-6f) ? (nextBoundaryX - origin.x()) / dx : 1e9f;
    float tMaxZ = (std::abs(dz) > 1e-6f) ? (nextBoundaryZ - origin.z()) / dz : 1e9f;

    auto cellOccludesInSegment = [&](int r, int c, float tEnter, float tExit) -> bool {
        if (r < 0 || r >= mapH || c < 0 || c >= mapW) {
            return false;
        }
        int tile = getTile(r, c);
        if (tile != TileCode::Wall && tile != TileCode::Crate &&
            tile != TileCode::CoreWall && tile != TileCode::DoorPocket) {
            return false;
        }
        float yEnter = origin.y() + normDir.y() * tEnter;
        float yExit = origin.y() + normDir.y() * tExit;
        float minY = std::min(yEnter, yExit);
        float maxY = std::max(yEnter, yExit);
        float heightLimit = (tile == TileCode::Crate) ? GameConfig::CRATE_HEIGHT : wallHeight;
        // Ray segment intersects vertical volume [0, heightLimit]
        return (minY <= heightLimit && maxY >= 0.0f);
    };

    float t = 0.0f;
    float firstExit = std::min({tMaxX, tMaxZ, maxCheckDist});
    if (cellOccludesInSegment(row, col, t, firstExit)) {
        return true;
    }

    while (true) {
        if (tMaxX < tMaxZ) {
            t = tMaxX;
            tMaxX += tDeltaX;
            col += stepX;
        } else {
            t = tMaxZ;
            tMaxZ += tDeltaZ;
            row += stepZ;
        }

        if (t >= maxCheckDist || col < 0 || col >= mapW || row < 0 || row >= mapH) {
            break;
        }

        float tExit = std::min({tMaxX, tMaxZ, maxCheckDist});
        if (cellOccludesInSegment(row, col, t, tExit)) {
            return true;
        }
    }

    return false;
}

Door* LevelManager::findTargetDoor(const QVector3D &cameraPos,
                                   const QVector3D &lookDir,
                                   CollisionSystem *collisionSystem) const
{
    if (m_doors.isEmpty()) {
        return nullptr;
    }

    QVector3D normDir = lookDir.normalized();
    if (normDir.isNull()) {
        return nullptr;
    }

    const float maxInteractionDist = 175.0f;
    const float bs = GameConfig::BLOCK_SIZE;

    Door *bestDoor = nullptr;
    float bestDist = maxInteractionDist + 1.0f;

    for (Door *door : m_doors) {
        if (!door || door->row() < 0 || door->col() < 0) {
            continue;
        }

        QVector3D bMin(door->col() * bs, 0.0f, door->row() * bs);
        QVector3D bMax((door->col() + 1) * bs, GameConfig::WALL_HEIGHT, (door->row() + 1) * bs);

        // Slab ray-vs-AABB intersection against full doorway aperture
        float tMin = 0.0f;
        float tMax = maxInteractionDist;
        bool miss = false;

        for (int axisIdx = 0; axisIdx < 3; ++axisIdx) {
            float origComp = (axisIdx == 0) ? cameraPos.x() : ((axisIdx == 1) ? cameraPos.y() : cameraPos.z());
            float dirComp  = (axisIdx == 0) ? normDir.x()   : ((axisIdx == 1) ? normDir.y()   : normDir.z());
            float minB     = (axisIdx == 0) ? bMin.x()      : ((axisIdx == 1) ? bMin.y()      : bMin.z());
            float maxB     = (axisIdx == 0) ? bMax.x()      : ((axisIdx == 1) ? bMax.y()      : bMax.z());

            if (std::abs(dirComp) < 1e-6f) {
                if (origComp < minB || origComp > maxB) {
                    miss = true;
                    break;
                }
            } else {
                float invD = 1.0f / dirComp;
                float t1 = (minB - origComp) * invD;
                float t2 = (maxB - origComp) * invD;
                if (t1 > t2) std::swap(t1, t2);
                tMin = std::max(tMin, t1);
                tMax = std::min(tMax, t2);
                if (tMin > tMax) {
                    miss = true;
                    break;
                }
            }
        }

        if (miss || tMax < 0.0f) {
            continue;
        }

        float hitDist = std::max(0.0f, tMin);
        if (hitDist > maxInteractionDist || hitDist >= bestDist) {
            continue;
        }

        if (isRayOccludedBefore(cameraPos, normDir, hitDist, collisionSystem)) {
            continue;
        }

        bestDist = hitDist;
        bestDoor = door;
    }

    return bestDoor;
}

bool LevelManager::evaluateDoorAccess(const Door *door, QString &outDenyReason) const
{
    outDenyReason.clear();
    if (!door) {
        return false;
    }

    const int count = collectedKeysCount();
    const int mask = collectedKeysMask();

    switch (door->doorType()) {
    case Door::DoorType::Standard:
        return true;

    case Door::DoorType::KeyLocked: {
        if (m_currentLevel == 1) {
            if (door->label() == QStringLiteral("ELECTRICAL VAULT BULKHEAD")) {
                if (m_puzzleManager && m_puzzleManager->isPowerSolved()) return true;
                outDenyReason = QStringLiteral("[LOCKED] RESTORE SUBSTATION POWER");
                return false;
            }
            if (door->label() == QStringLiteral("PASSWORD VAULT BULKHEAD")) {
                if (m_puzzleManager && m_puzzleManager->isSecuritySolved()) return true;
                outDenyReason = QStringLiteral("[LOCKED] ENTER PASSCODE AT KEYPAD");
                return false;
            }
        }
        const int reqIdx = door->requiredKeyIndex();
        const int reqMask = door->requiredKeyMask();
        const int reqCount = door->requiredKeyCount();

        if (reqIdx >= 0 && reqIdx < 4 && !hasKey(reqIdx)) {
            outDenyReason = QStringLiteral("[LOCKED] NEED ACCESS KEY %1 (%2/4)").arg(reqIdx + 1).arg(count);
            return false;
        }
        if (reqMask != 0 && (mask & reqMask) != reqMask) {
            outDenyReason = QStringLiteral("[LOCKED] MISSING REQUIRED ACCESS KEY (%1/4)").arg(count);
            return false;
        }
        if (reqCount > 0 && count < reqCount) {
            outDenyReason = QStringLiteral("[LOCKED] NEED %1 ACCESS KEYS (%2/%1)").arg(reqCount).arg(count);
            return false;
        }
        return true;
    }

    case Door::DoorType::AreaLocked: {
        const int reqMask = door->requiredKeyMask();
        const int reqCount = (door->requiredKeyCount() > 0) ? door->requiredKeyCount() : ((reqMask != 0) ? popcount4(reqMask) : 4);
        if (reqMask != 0 && (mask & reqMask) != reqMask) {
            outDenyReason = QStringLiteral("[LOCKED] NEED %1 ACCESS KEYS (%2/%1)").arg(reqCount).arg(count);
            return false;
        }
        if (count < reqCount) {
            outDenyReason = QStringLiteral("[LOCKED] NEED %1 ACCESS KEYS (%2/%1)").arg(reqCount).arg(count);
            return false;
        }
        return true;
    }

    case Door::DoorType::MainExit: {
        const int reqKeys = (door->requiredKeyCount() > 0) ? door->requiredKeyCount() : totalKeysRequired();
        const int reqMask = door->requiredKeyMask();
        const bool keysSatisfied = (count >= reqKeys) && (reqMask == 0 || (mask & reqMask) == reqMask);

        if (m_currentLevel == 1) {
            if (m_puzzleManager && !m_puzzleManager->isPowerSolved()) {
                outDenyReason = QStringLiteral("[POWER FAILURE] REPAIR ELECTRICAL SWITCHBOARD IN SECTOR K4 TO ENERGIZE BULKHEAD CARD READER");
                return false;
            }
            if (!keysSatisfied) {
                outDenyReason = QStringLiteral("[LOCKED] 4 ACCESS KEYS REQUIRED (%1/4)").arg(count);
                return false;
            }
            return true;
        }

        const bool bossRequired = door->requiresBossDefeated() || (m_currentLevel == 3);
        const bool bossSatisfied = !bossRequired || (m_bossCompleted && m_activeVentsRemaining == 0);

        if (!keysSatisfied && !bossSatisfied) {
            outDenyReason = QStringLiteral("[LOCKED] NEED %1 ACCESS KEYS (%2/%1) & DESTROY VENTS (%3/4 REMAINING)")
                                .arg(reqKeys)
                                .arg(count)
                                .arg(m_activeVentsRemaining);
            return false;
        }
        if (!keysSatisfied) {
            outDenyReason = QStringLiteral("[LOCKED] NEED %1 ACCESS KEYS (%2/%1)").arg(reqKeys).arg(count);
            return false;
        }
        if (!bossSatisfied) {
            outDenyReason = QStringLiteral("[LOCKED] DESTROY COOLING VENTS (%1/4 REMAINING)").arg(m_activeVentsRemaining);
            return false;
        }
        return true;
    }
    }

    return false;
}

QString LevelManager::buildDoorPrompt(const Door *door,
                                      const QVector3D &playerPos,
                                      EnemyManager *enemyManager) const
{
    if (!door) {
        return QString();
    }

    switch (door->doorState()) {
    case Door::DoorState::Locked: {
        QString denyReason;
        if (!evaluateDoorAccess(door, denyReason)) {
            return denyReason;
        }
        if (door->doorType() == Door::DoorType::MainExit) {
            return (door->requiresBossDefeated() || m_currentLevel == 3)
                ? QStringLiteral("EXTRACTION AVAILABLE — PRESS E")
                : QStringLiteral("[E] UNLOCK EXIT DOOR");
        }
        return QStringLiteral("[E] UNLOCK DOOR");
    }
    case Door::DoorState::Closed:
        return (door->doorType() == Door::DoorType::MainExit)
            ? QStringLiteral("[E] OPEN EXIT DOOR")
            : QStringLiteral("[E] OPEN DOOR");
    case Door::DoorState::Open:
        return isDoorTileObstructed(door, playerPos, enemyManager)
            ? QStringLiteral("DOOR OBSTRUCTED")
            : QStringLiteral("[E] CLOSE DOOR");
    case Door::DoorState::Opening:
    case Door::DoorState::Closing:
        return QString();
    }
    return QString();
}

void LevelManager::updateInteractionPrompt(const QVector3D &playerPos, EnemyManager *enemyManager)
{
    QString nextPrompt = buildDoorPrompt(m_targetDoor.data(), playerPos, enemyManager);

    // Key 2 Laser Cage proximity prompt
    if (nextPrompt.isEmpty() && m_currentLevel == 1 && m_laserCageActive) {
        float cageDist = (QVector2D(playerPos.x(), playerPos.z()) - QVector2D(4150.0f, 2650.0f)).length();
        if (cageDist < 260.0f) {
            int rem = relaysRemaining();
            if (rem == 3) {
                nextPrompt = QStringLiteral("[LASER CAGE LOCKED] SHOOT THE 3 OVERHEAD POWER RELAYS IN THE CEILING");
            } else if (rem == 2) {
                nextPrompt = QStringLiteral("[LASER CAGE LOCKED] SHOOT 2 REMAINING OVERHEAD POWER RELAYS IN THE CEILING");
            } else if (rem == 1) {
                nextPrompt = QStringLiteral("[LASER CAGE LOCKED] SHOOT THE FINAL OVERHEAD POWER RELAY IN THE CEILING");
            } else {
                nextPrompt = QStringLiteral("ALL OVERHEAD POWER RELAYS DESTROYED — LASER CAGE DISABLED");
            }
        }
    }

    if (m_interactionPrompt != nextPrompt) {
        m_interactionPrompt = nextPrompt;
        emit interactionPromptChanged();
    }
}

void LevelManager::updateDoors(float deltaTime,
                               const QVector3D &playerPos,
                               const QVector3D &cameraPos,
                               const QVector3D &lookDir,
                               CollisionSystem *collisionSystem,
                               EnemyManager *enemyManager,
                               bool playerAlive)
{
    for (Door *door : m_doors) {
        if (door) {
            bool checkEntityOverlap = (door->doorState() == Door::DoorState::Closing ||
                                       door->doorState() == Door::DoorState::Opening);
            bool obstructed = checkEntityOverlap
                ? isDoorTileObstructed(door, playerPos, enemyManager)
                : false;
            door->update(deltaTime, obstructed);
        }
    }

    Door *found = playerAlive ? findTargetDoor(cameraPos, lookDir, collisionSystem) : nullptr;
    if (m_targetDoor.data() != found) {
        m_targetDoor = found;
        emit targetDoorChanged();
    }

    updateInteractionPrompt(playerPos, enemyManager);
}

bool LevelManager::interactWithTargetDoor(const QVector3D &playerPos,
                                          EnemyManager *enemyManager,
                                          bool playerAlive)
{
    if (!playerAlive) {
        return false;
    }

    Door *door = m_targetDoor.data();
    if (!door) {
        return false;
    }

    // Prevent mid-animation conflicting inputs
    if (door->doorState() == Door::DoorState::Opening ||
        door->doorState() == Door::DoorState::Closing) {
        return false;
    }

    if (door->doorState() == Door::DoorState::Locked) {
        QString denyReason;
        bool accessGranted = evaluateDoorAccess(door, denyReason);
        if (!accessGranted) {
            bool ok = door->interact(false, denyReason, false);
            Q_UNUSED(ok);
            emit doorInteractionFeedback(denyReason, QStringLiteral("#e74c3c"));
            updateInteractionPrompt(playerPos, enemyManager);
            return false;
        }
        bool opened = door->interact(true, QString(), false);
        if (opened) {
            QString unlockedMsg = (door->doorType() == Door::DoorType::MainExit)
                ? QStringLiteral("EXIT UNLOCKED — PROCEED TO EXTRACTION")
                : QStringLiteral("ACCESS GRANTED — DOOR UNLOCKED");
            emit doorInteractionFeedback(unlockedMsg, QStringLiteral("#2ecc71"));
        }
        updateInteractionPrompt(playerPos, enemyManager);
        return opened;
    }

    if (door->doorState() == Door::DoorState::Open) {
        bool obstructed = isDoorTileObstructed(door, playerPos, enemyManager);
        if (obstructed) {
            door->interact(true, QString(), true);
            emit doorInteractionFeedback(QStringLiteral("DOOR OBSTRUCTED — CLEAR DOORWAY"), QStringLiteral("#e67e22"));
            updateInteractionPrompt(playerPos, enemyManager);
            return false;
        }
        bool closing = door->interact(true, QString(), false);
        updateInteractionPrompt(playerPos, enemyManager);
        return closing;
    }

    // Closed -> Opening
    bool opening = door->interact(true, QString(), false);
    updateInteractionPrompt(playerPos, enemyManager);
    return opening;
}

bool LevelManager::setDoorOpenRemote(int index, bool open)
{
    Door *door = doorAt(index);
    if (!door) return false;

    if (open) {
        if (door->doorState() == Door::DoorState::Locked ||
            door->doorState() == Door::DoorState::Closed ||
            door->doorState() == Door::DoorState::Closing) {
            if (door->doorState() == Door::DoorState::Closing) {
                door->setOpen(true);
                return true;
            }
            return door->tryOpen(true, QString());
        }
        return false;
    } else {
        if (door->doorState() == Door::DoorState::Open ||
            door->doorState() == Door::DoorState::Opening) {
            if (door->doorState() == Door::DoorState::Opening) {
                door->setOpen(false);
                return true;
            }
            return door->tryClose(false);
        }
        return false;
    }
}

void LevelManager::reconcileDoorState(int index, bool shouldBeOpen)
{
    Door *door = doorAt(index);
    if (!door) return;

    if (shouldBeOpen) {
        if (door->doorState() != Door::DoorState::Open &&
            door->doorState() != Door::DoorState::Opening) {
            door->tryOpen(true, QString());
        }
    } else {
        if (door->doorState() == Door::DoorState::Open ||
            door->doorState() == Door::DoorState::Opening) {
            if (door->doorState() == Door::DoorState::Opening) {
                door->setOpen(false);
            } else {
                door->tryClose(false);
            }
        }
    }
}

// ==================== MISSION KEY PROGRESSION SYSTEM (DAY 2) ====================

int LevelManager::popcount4(int mask) const
{
    int clamped = mask & 0xF;
    int count = 0;
    for (int bit = 0; bit < 4; ++bit) {
        if ((clamped & (1 << bit)) != 0) {
            ++count;
        }
    }
    return count;
}

int LevelManager::collectedKeysMaskForLevel(int level) const
{
    int idx = qBound(1, level, m_maxLevels);
    return m_keyMasks[static_cast<size_t>(idx)] & 0xF;
}

int LevelManager::collectedKeysCountForLevel(int level) const
{
    return popcount4(collectedKeysMaskForLevel(level));
}

int LevelManager::collectedKeysMask() const
{
    if (m_currentLevel < 1 || m_currentLevel > m_maxLevels) {
        return 0;
    }
    return collectedKeysMaskForLevel(m_currentLevel);
}

int LevelManager::collectedKeysCount() const
{
    if (m_currentLevel < 1 || m_currentLevel > m_maxLevels) {
        return 0;
    }
    return collectedKeysCountForLevel(m_currentLevel);
}

int LevelManager::totalKeysRequired() const
{
    return 4;
}

QVariantList LevelManager::levelKeys() const
{
    QVariantList list;
    list.reserve(m_levelKeys.size());
    for (AccessKeyPickup *key : m_levelKeys) {
        list.append(QVariant::fromValue(key));
    }
    return list;
}

BossArena* LevelManager::bossArena() const
{
    return m_bossArena.data();
}

void LevelManager::setBossArena(BossArena *arena)
{
    if (m_bossArena.data() == arena) {
        return;
    }

    if (m_ventsConn) {
        disconnect(m_ventsConn);
    }
    if (m_bossConn) {
        disconnect(m_bossConn);
    }

    m_bossArena = arena;
    if (arena) {
        m_ventsConn = connect(arena, &BossArena::ventsCountChanged, this, [this](int activeCount) {
            bool defeated = m_bossArena ? m_bossArena->isBossDefeated() : m_bossCompleted;
            setBossProgress(activeCount, defeated);
        });
        m_bossConn = connect(arena, &BossArena::bossDefeatedChanged, this, [this](bool defeated) {
            int activeCount = m_bossArena ? m_bossArena->activeVentsCount() : m_activeVentsRemaining;
            setBossProgress(activeCount, defeated);
        });
        setBossProgress(arena->activeVentsCount(), arena->isBossDefeated());
    }

    emit bossArenaChanged();
}

PuzzleManager* LevelManager::puzzleManager() const
{
    return m_puzzleManager.data();
}

void LevelManager::setPuzzleManager(PuzzleManager *pm)
{
    if (m_puzzleManager.data() != pm) {
        m_puzzleManager = pm;
        if (m_puzzleManager) {
            m_puzzleManager->setLevel1Variant(m_level1Variant);
            connect(m_puzzleManager.data(), &PuzzleManager::barrierOpened, this, [this](int barrierId){
                if (barrierId == 2) {
                    for (Door *d : m_doors) {
                        if (d && d->label() == QStringLiteral("ELECTRICAL VAULT BULKHEAD")) {
                            d->tryOpen(true);
                        }
                    }
                } else if (barrierId == 3) {
                    for (Door *d : m_doors) {
                        if (d && d->label() == QStringLiteral("PASSWORD VAULT BULKHEAD")) {
                            d->tryOpen(true);
                        }
                    }
                }
            });
        }
        emit puzzleManagerChanged();
    }
}

bool LevelManager::isBossCompleted() const
{
    return m_bossCompleted;
}

int LevelManager::activeVentsRemaining() const
{
    return m_activeVentsRemaining;
}

bool LevelManager::isExtractionAvailable() const
{
    if (!hasAllKeys()) {
        return false;
    }
    if (m_currentLevel == 1) {
        if (m_puzzleManager && !m_puzzleManager->isPowerSolved()) {
            return false;
        }
    }
    if (m_currentLevel == 3) {
        return m_bossCompleted && (m_activeVentsRemaining == 0);
    }
    return true;
}

void LevelManager::setBossProgress(int activeVentsRemaining, bool bossCompleted)
{
    int clampedVents = qBound(0, activeVentsRemaining, 4);
    if (m_activeVentsRemaining == clampedVents && m_bossCompleted == bossCompleted) {
        return;
    }
    m_activeVentsRemaining = clampedVents;
    m_bossCompleted = bossCompleted;

    // Immediately refresh HUD locked door prompt if targeting an extraction/exit door
    if (m_targetDoor && m_targetDoor->doorState() == Door::DoorState::Locked) {
        updateInteractionPrompt(QVector3D(), nullptr);
    }
    emit missionProgressChanged();
}

bool LevelManager::hasKey(int keyIndex, int level) const
{
    if (keyIndex < 0 || keyIndex >= 4) {
        return false;
    }
    int targetLevel = (level > 0) ? level : m_currentLevel;
    if (targetLevel < 1 || targetLevel > m_maxLevels) {
        return false;
    }
    return (collectedKeysMaskForLevel(targetLevel) & (1 << keyIndex)) != 0;
}

bool LevelManager::hasAllKeys(int level) const
{
    int targetLevel = (level > 0) ? level : m_currentLevel;
    if (targetLevel < 1 || targetLevel > m_maxLevels) {
        return false;
    }
    int required = (targetLevel == 1) ? totalKeysRequired() : 4;
    return collectedKeysCountForLevel(targetLevel) >= required;
}

bool LevelManager::collectKey(int keyIndex, bool playerAlive)
{
    if (!playerAlive || m_currentLevel < 1 || m_currentLevel > m_maxLevels) {
        return false;
    }
    if (keyIndex < 0 || keyIndex >= 4) {
        return false;
    }

    int &mask = m_keyMasks[static_cast<size_t>(m_currentLevel)];
    const int bit = (1 << keyIndex);
    if ((mask & bit) != 0) {
        // Idempotent guard: already collected on this level
        return false;
    }

    mask |= bit;
    syncKeysFromMask();

    QString label = QStringLiteral("ACCESS KEY %1").arg(keyIndex + 1);
    for (const AccessKeyPickup *pickup : m_levelKeys) {
        if (pickup && pickup->keyIndex() == keyIndex && !pickup->keyName().isEmpty()) {
            label = pickup->keyName();
            break;
        }
    }

    const int count = popcount4(mask);
    qDebug() << "[LevelManager] Collected" << label << "on Level" << m_currentLevel
             << "-> Progress:" << count << "/ 4 (mask=" << mask << ")";

    if (m_targetDoor && m_targetDoor->doorState() == Door::DoorState::Locked) {
        updateInteractionPrompt(QVector3D(), nullptr);
    }

    emit keyCollected(keyIndex, label, count, 4);
    emit missionKeysChanged(m_currentLevel, count, mask);
    emit missionProgressChanged();
    return true;
}

bool LevelManager::collectKeyRemote(int keyIndex)
{
    if (m_currentLevel < 1 || m_currentLevel > m_maxLevels || keyIndex < 0 || keyIndex >= 4) {
        return false;
    }

    int &mask = m_keyMasks[static_cast<size_t>(m_currentLevel)];
    const int bit = (1 << keyIndex);
    if ((mask & bit) != 0) {
        return false;
    }

    mask |= bit;
    syncKeysFromMask();

    const int count = popcount4(mask);
    if (m_targetDoor && m_targetDoor->doorState() == Door::DoorState::Locked) {
        updateInteractionPrompt(QVector3D(), nullptr);
    }

    emit missionKeysChanged(m_currentLevel, count, mask);
    emit missionProgressChanged();
    return true;
}

void LevelManager::resetCurrentLevelKeys()
{
    resetMissionKeys(m_currentLevel);
}

void LevelManager::resetMissionKeys(int level)
{
    if (level <= 0) {
        resetAllCampaignKeys();
        return;
    }
    if (level > m_maxLevels) {
        return;
    }

    m_keyMasks[static_cast<size_t>(level)] = 0;
    if (level == m_currentLevel) {
        syncKeysFromMask();
        resetGasEmergency();
        if (m_targetDoor && m_targetDoor->doorState() == Door::DoorState::Locked) {
            updateInteractionPrompt(QVector3D(), nullptr);
        }
        emit missionKeysChanged(m_currentLevel, 0, 0);
        emit missionProgressChanged();
    }
}

void LevelManager::resetAllCampaignKeys()
{
    m_keyMasks.fill(0);
    syncKeysFromMask();
    if (m_targetDoor && m_targetDoor->doorState() == Door::DoorState::Locked) {
        updateInteractionPrompt(QVector3D(), nullptr);
    }
    emit missionKeysChanged(m_currentLevel, collectedKeysCount(), collectedKeysMask());
    emit missionProgressChanged();
}

AccessKeyPickup* LevelManager::addKey(int row, int col, int keyIndex, const QString &name)
{
    if (row < 0 || row >= mapHeight() || col < 0 || col >= mapWidth()) {
        qWarning() << "[LevelManager] Ignoring out-of-bounds key at (" << row << "," << col << ")";
        return nullptr;
    }
    if (keyIndex < 0 || keyIndex >= 4) {
        qWarning() << "[LevelManager] Ignoring invalid keyIndex:" << keyIndex;
        return nullptr;
    }

    const float bs = GameConfig::BLOCK_SIZE;
    float floorHeight = LevelData::getFloorHeight(m_currentLevel, row, col);
    QVector3D pos((col + 0.5f) * bs, floorHeight + 35.0f, (row + 0.5f) * bs);

    AccessKeyPickup *pickup = new AccessKeyPickup(this);
    pickup->configure(m_currentLevel, keyIndex, pos, name);
    pickup->setCollected(hasKey(keyIndex));
    m_levelKeys.append(pickup);

    emit levelKeysChanged();
    return pickup;
}

void LevelManager::clearKeys()
{
    if (!m_levelKeys.isEmpty()) {
        QList<AccessKeyPickup*> oldKeys = m_levelKeys;
        m_levelKeys.clear();
        for (AccessKeyPickup *k : oldKeys) {
            if (k) {
                k->deleteLater();
            }
        }
        emit levelKeysChanged();
    }
}

void LevelManager::rebuildKeysForLevel(int level)
{
    clearKeys();

    const QList<KeyDef> defs = LevelData::getLevelKeys(level, m_level1Variant);
    for (const KeyDef &def : defs) {
        addKey(def.row, def.col, def.keyIndex, def.name);
    }
    syncKeysFromMask();
}

void LevelManager::syncKeysFromMask()
{
    for (AccessKeyPickup *pickup : m_levelKeys) {
        if (pickup) {
            pickup->setCollected(hasKey(pickup->keyIndex()));
        }
    }
}

void LevelManager::updateKeys(float deltaTime, const QVector3D &playerPos, bool playerAlive)
{
    for (AccessKeyPickup *pickup : m_levelKeys) {
        if (!pickup) {
            continue;
        }
        pickup->update(deltaTime);
        if (m_currentLevel == 1) {
            // Key 0 (Kiting Bay Vault) is locked inside the vault until the riddle is solved
            if (pickup->keyIndex() == 0 && m_puzzleManager && !m_puzzleManager->isRiddleSolved()) {
                continue;
            }
            // Key 1 (Shooting Gallery) is locked inside laser cage until all 3 power relays are destroyed
            if (pickup->keyIndex() == 1 && m_laserCageActive) {
                if (playerAlive && pickup->isPlayerInRange(playerPos, playerAlive)) {
                    static float s_lastCageNotice = 0.0f;
                    int rem = relaysRemaining();
                    emit doorInteractionFeedback(
                        QStringLiteral("[CONTAINMENT ACTIVE] SHOOT %1 OVERHEAD POWER RELAY%2 IN THE CEILING TO DISABLE LASER CAGE")
                            .arg(rem)
                            .arg(rem > 1 ? QStringLiteral("S") : QStringLiteral("")),
                        QStringLiteral("#e74c3c")
                    );
                }
                continue;
            }
        }
        if (playerAlive && pickup->isPlayerInRange(playerPos, playerAlive)) {
            collectKey(pickup->keyIndex(), playerAlive);
        }
    }
}

int LevelManager::playerCount() const
{
    return m_playerCount;
}

void LevelManager::setPlayerCount(int count)
{
    if (count < 1) count = 1;
    if (m_playerCount != count) {
        m_playerCount = count;
        emit playerCountChanged(m_playerCount);
        int newVariant = (m_playerCount >= 3) ? 2 : 1;
        if (m_level1Variant != newVariant) {
            m_level1Variant = newVariant;
            emit level1VariantChanged(m_level1Variant);
            if (m_currentLevel == 1) {
                loadLevel(1, true);
            }
        }
    }
}

int LevelManager::level1Variant() const
{
    return m_level1Variant;
}

bool LevelManager::isGasLeakActive() const
{
    return m_gasLeakActive;
}

float LevelManager::gasLeakTimeRemaining() const
{
    return m_gasLeakTimeRemaining;
}

int LevelManager::gasLeakRepairStage() const
{
    return m_gasLeakRepairStage;
}

QString LevelManager::gasLeakRoomName() const
{
    return m_gasLeakRoomName;
}

QVector3D LevelManager::gasStationPosition() const
{
    return m_gasStationPos;
}

void LevelManager::triggerGasLeakEmergency()
{
    // Permanently disabled per player preference
    m_gasLeakActive = false;
    m_gasLeakResolved = true;
}

void LevelManager::purgeGasEmergency()
{
    m_gasLeakActive = false;
    m_gasLeakResolved = true;
    emit gasEmergencyChanged();
}

void LevelManager::resetGasEmergency()
{
    m_levelTime = 0.0f;
    m_gasLeakActive = false;
    m_gasLeakResolved = true;
    m_gasLeakRepairStage = 3;
    m_gasLeakTimeRemaining = 9999.0f;
    m_gasLeakTriggerTime = 1e9f;
    emit gasEmergencyChanged();
}

void LevelManager::interactGasStation(const QVector3D &playerPos)
{
    Q_UNUSED(playerPos);
    // Disabled
}

void LevelManager::updateGasEmergency(float deltaTime, Player *player)
{
    Q_UNUSED(deltaTime);
    Q_UNUSED(player);
    // Permanently disabled per player preference
    m_gasLeakActive = false;
    m_gasLeakResolved = true;
}

// ==================== LEVEL 1: MULTI-HEIGHT QUERIES ====================

float LevelManager::getFloorHeight(int row, int col) const
{
    return LevelData::getFloorHeight(m_currentLevel, row, col);
}

float LevelManager::getCeilingHeight(int row, int col) const
{
    return LevelData::getCeilingHeight(m_currentLevel, row, col);
}

float LevelManager::getFloorHeightAtWorldPos(float x, float z) const
{
    int col = qFloor(x / GameConfig::BLOCK_SIZE);
    int row = qFloor(z / GameConfig::BLOCK_SIZE);
    return getFloorHeight(row, col);
}

float LevelManager::getCeilingHeightAtWorldPos(float x, float z) const
{
    int col = qFloor(x / GameConfig::BLOCK_SIZE);
    int row = qFloor(z / GameConfig::BLOCK_SIZE);
    return getCeilingHeight(row, col);
}

// ==================== LEVEL 1: SHOOTABLE POWER RELAYS & LASER CAGE ====================

bool LevelManager::isLaserCageActive() const
{
    return m_laserCageActive;
}

void LevelManager::setLaserCageActive(bool active)
{
    if (m_laserCageActive != active) {
        m_laserCageActive = active;
        emit laserCageChanged();
    }
}

int LevelManager::relaysRemaining() const
{
    int count = 0;
    for (const auto &r : m_powerRelays) {
        if (!r.destroyed) count++;
    }
    return count;
}

QVariantList LevelManager::powerRelays() const
{
    QVariantList list;
    for (int i = 0; i < m_powerRelays.size(); ++i) {
        QVariantMap m;
        m[QStringLiteral("x")] = m_powerRelays[i].position.x();
        m[QStringLiteral("y")] = m_powerRelays[i].position.y();
        m[QStringLiteral("z")] = m_powerRelays[i].position.z();
        m[QStringLiteral("destroyed")] = m_powerRelays[i].destroyed;
        m[QStringLiteral("index")] = i;
        list.append(m);
    }
    return list;
}

int LevelManager::checkRayHitRelays(const QVector3D &origin, const QVector3D &dir, float &outHitDist)
{
    if (m_currentLevel != 1) return -1;
    outHitDist = 1e9f;
    int hitIdx = -1;

    for (int i = 0; i < m_powerRelays.size(); ++i) {
        if (m_powerRelays[i].destroyed) continue;

        // Ray to sphere intersection test
        QVector3D oc = origin - m_powerRelays[i].position;
        float b = QVector3D::dotProduct(oc, dir);
        float c = QVector3D::dotProduct(oc, oc) - (m_powerRelays[i].radius * m_powerRelays[i].radius);
        float discriminant = b * b - c;
        if (discriminant >= 0.0f) {
            float dist = -b - qSqrt(discriminant);
            if (dist > 0.0f && dist < outHitDist) {
                outHitDist = dist;
                hitIdx = i;
            }
        }
    }
    return hitIdx;
}

bool LevelManager::destroyRelay(int index)
{
    if (index < 0 || index >= m_powerRelays.size() || m_powerRelays[index].destroyed) return false;
    m_powerRelays[index].destroyed = true;
    emit relaysChanged();
    emit relayDestroyed(index);

    int remaining = relaysRemaining();
    qDebug() << "[LevelManager] Power Relay" << (index + 1) << "DESTROYED! Remaining:" << remaining;

    if (remaining == 0 && m_laserCageActive) {
        m_laserCageActive = false;
        emit laserCageChanged();
        emit doorInteractionFeedback(QStringLiteral("ALL OVERHEAD POWER RELAYS DESTROYED! LASER CAGE DISABLED."), QStringLiteral("#00f0ff"));
        qDebug() << "[LevelManager] All 3 relays destroyed. Laser cage deactivated!";
    } else {
        emit doorInteractionFeedback(QStringLiteral("OVERHEAD POWER RELAY DESTROYED (%1/3 REMAINING)").arg(remaining), QStringLiteral("#f1c40f"));
    }
    return true;
}

bool LevelManager::destroyRelayRemote(int index)
{
    if (index < 0 || index >= m_powerRelays.size() || m_powerRelays[index].destroyed) return false;
    m_powerRelays[index].destroyed = true;
    emit relaysChanged();

    int remaining = relaysRemaining();
    if (remaining == 0 && m_laserCageActive) {
        m_laserCageActive = false;
        emit laserCageChanged();
    }
    return true;
}

void LevelManager::reconcileRelays(const QVariantList &destroyedIndices, bool laserCageActive)
{
    bool changed = false;
    for (const QVariant &v : destroyedIndices) {
        int idx = v.toInt();
        if (idx >= 0 && idx < m_powerRelays.size() && !m_powerRelays[idx].destroyed) {
            m_powerRelays[idx].destroyed = true;
            changed = true;
        }
    }
    if (changed) {
        emit relaysChanged();
    }
    setLaserCageActive(laserCageActive);
}

// ==================== LEVEL 1: 4-DIGIT ENVIRONMENTAL CODE ====================

int LevelManager::k1Digit() const { return m_k1Digit; }
int LevelManager::k2Digit() const { return m_k2Digit; }
int LevelManager::k3Digit() const { return m_k3Digit; }
int LevelManager::k4Digit() const { return m_k4Digit; }
QString LevelManager::overrideCode() const { return m_overrideCode; }
bool LevelManager::isOverrideCodeSolved() const { return m_overrideCodeSolved; }

void LevelManager::setOverrideCodeSolved(bool solved)
{
    if (m_overrideCodeSolved != solved) {
        m_overrideCodeSolved = solved;
        emit overrideCodeSolvedChanged();
    }
}
bool LevelManager::isKeypadVisible() const { return m_keypadVisible; }

void LevelManager::setKeypadVisible(bool visible)
{
    if (m_keypadVisible != visible) {
        m_keypadVisible = visible;
        emit keypadVisibleChanged();
    }
}

void LevelManager::openExitKeypad()
{
    if (m_currentLevel != 1) return;
    setKeypadVisible(true);
}

void LevelManager::closeExitKeypad()
{
    setKeypadVisible(false);
}

bool LevelManager::submitOverrideCode(const QString &code)
{
    if (m_currentLevel != 1) return false;
    if (code.trimmed() == m_overrideCode) {
        m_overrideCodeSolved = true;
        setKeypadVisible(false);
        emit overrideCodeSolvedChanged();
        emit doorInteractionFeedback(QStringLiteral("ACCESS GRANTED: EXIT ELEVATOR BULKHEAD UNLOCKED"), QStringLiteral("#2ecc71"));

        // Unlock Exit Elevator door (door 0)
        Door *exitDoor = doorAt(0);
        if (exitDoor) {
            exitDoor->tryOpen(true);
        }
        return true;
    } else {
        emit doorInteractionFeedback(QStringLiteral("INVALID OVERRIDE CODE — CHECK ROOM MONITORS"), QStringLiteral("#e74c3c"));
        return false;
    }
}

// ==================== LEVEL 1: SPRINT SENSORS & STORAGE AMBUSH ====================

QVariantList LevelManager::sprintSensors() const
{
    QVariantList list;
    for (int i = 0; i < m_sprintSensors.size(); ++i) {
        QVariantMap m;
        m[QStringLiteral("x")] = m_sprintSensors[i].position.x();
        m[QStringLiteral("y")] = m_sprintSensors[i].position.y();
        m[QStringLiteral("z")] = m_sprintSensors[i].position.z();
        m[QStringLiteral("tripped")] = m_sprintSensors[i].tripped;
        m[QStringLiteral("cooldown")] = m_sprintSensors[i].cooldown;
        m[QStringLiteral("index")] = i;
        list.append(m);
    }
    return list;
}

void LevelManager::updateSensors(float deltaTime, const QVector3D &playerPos, bool isSprinting, EnemyManager *enemyMgr)
{
    if (m_currentLevel != 1) return;

    float bs = GameConfig::BLOCK_SIZE;
    float minX = 22.0f * bs;
    float maxX = 26.0f * bs;

    bool stateChanged = false;
    for (int i = 0; i < m_sprintSensors.size(); ++i) {
        auto &sensor = m_sprintSensors[i];
        if (sensor.cooldown > 0.0f) {
            sensor.cooldown -= deltaTime;
            if (sensor.cooldown <= 0.0f) {
                sensor.cooldown = 0.0f;
                sensor.tripped = false;
                stateChanged = true;
            }
        }

        // Tripped ONLY when entered while sprinting
        if (isSprinting && sensor.cooldown <= 0.0f) {
            if (playerPos.x() >= minX && playerPos.x() <= maxX) {
                float dz = qAbs(playerPos.z() - sensor.z);
                if (dz < 75.0f) {
                    sensor.tripped = true;
                    sensor.cooldown = 30.0f; // 30s cooldown
                    stateChanged = true;
                    emit sensorTripped(i, sensor.position);
                    emit doorInteractionFeedback(QStringLiteral("MOTION SENSOR TRIPPED! SPRINT DETECTED!"), QStringLiteral("#e74c3c"));

                    if (enemyMgr) {
                        // Spawn 1 shock drone to investigate tripped sensor
                        enemyMgr->spawnDrone(sensor.position + QVector3D(0.0f, 0.0f, -60.0f), false);
                    }
                }
            }
        }
    }

    if (stateChanged) {
        emit sprintSensorsChanged();
    }
}

bool LevelManager::isStorageAmbushTriggered() const
{
    return m_storageAmbushTriggered;
}

void LevelManager::checkStorageAmbush(const QVector3D &playerPos, EnemyManager *enemyMgr)
{
    if (m_currentLevel != 1) return;

    float minX = 1650.0f;
    float maxX = 3150.0f;
    float minZ = 550.0f;
    float maxZ = 1450.0f;

    if (playerPos.x() >= minX && playerPos.x() <= maxX && playerPos.z() >= minZ && playerPos.z() <= maxZ) {
        if (!m_storageAmbushTriggered) {
            m_storageAmbushTriggered = true;
            emit storageAmbushTriggeredChanged();
            emit storageAmbushTriggered();
            emit doorInteractionFeedback(QStringLiteral("STORAGE WAREHOUSE DEFENSES ALERTED!"), QStringLiteral("#e74c3c"));
            qDebug() << "[LevelManager] Player entered STORAGE ROOM! Defenses triggered.";
        }
        if (enemyMgr) {
            // All enemies inside the storage warehouse immediately engage and attack
            QRectF storageBounds(minX, minZ, maxX - minX, maxZ - minZ);
            enemyMgr->alertEnemiesInArea(storageBounds, playerPos);
        }
    }
}

void LevelManager::spawnLevel1DynamicEnemies(EnemyManager *enemyManager)
{
    if (!enemyManager || m_currentLevel != 1) return;

    // Key 1 (Sphinx Vault): Guarantee 3-4 Drones ALWAYS spawn in the Key 1 chamber
    int k1DroneCount = QRandomGenerator::global()->bounded(3, 5); // 3 or 4 drones
    QList<QVector3D> k1Anchors = {
        QVector3D(850.0f, 0.0f, 2850.0f),
        QVector3D(1250.0f, 0.0f, 2850.0f),
        QVector3D(850.0f, 0.0f, 3450.0f),
        QVector3D(1250.0f, 0.0f, 3450.0f)
    };
    std::shuffle(k1Anchors.begin(), k1Anchors.end(), *QRandomGenerator::global());
    for (int i = 0; i < k1DroneCount && i < k1Anchors.size(); ++i) {
        // Alternating mix of Shock Drones (canShoot=false) and Ranged Gunship Drones (canShoot=true)
        bool canShoot = (i % 2 == 1);
        enemyManager->spawnDrone(k1Anchors[i], canShoot);
    }

    // Key 3 (Sentinel Patrol): Ensure two Sentinel robots ALWAYS guard Key 3 alcove while opening/patrolling
    QRectF k3Leash(450.0f, 550.0f, 1150.0f, 1250.0f);
    enemyManager->spawnSentinel(QVector3D(750.0f, 0.0f, 1150.0f),
                                { QVector3D(750.0f, 0.0f, 1150.0f), QVector3D(750.0f, 0.0f, 1550.0f),
                                  QVector3D(1050.0f, 0.0f, 1550.0f), QVector3D(750.0f, 0.0f, 1550.0f) },
                                k3Leash);
    enemyManager->spawnSentinel(QVector3D(1350.0f, 0.0f, 1150.0f),
                                { QVector3D(1350.0f, 0.0f, 1150.0f), QVector3D(1350.0f, 0.0f, 750.0f),
                                  QVector3D(1050.0f, 0.0f, 750.0f), QVector3D(1350.0f, 0.0f, 750.0f) },
                                k3Leash);

    // Storage Room (Warehouse): Max 2 Sentinels and Max 5 Drones in the storage room
    QRectF storageLeash(1650.0f, 550.0f, 1500.0f, 900.0f);
    enemyManager->spawnSentinel(QVector3D(2050.0f, 0.0f, 950.0f),
                                { QVector3D(2050.0f, 0.0f, 950.0f), QVector3D(2050.0f, 0.0f, 1250.0f) },
                                storageLeash);
    enemyManager->spawnSentinel(QVector3D(2650.0f, 0.0f, 950.0f),
                                { QVector3D(2650.0f, 0.0f, 950.0f), QVector3D(2650.0f, 0.0f, 1250.0f) },
                                storageLeash);

    int storageDroneCount = 5; // Exactly 5 drones (max 5)
    QList<QVector3D> storageAnchors = {
        QVector3D(1950.0f, 0.0f, 750.0f),
        QVector3D(2350.0f, 0.0f, 750.0f),
        QVector3D(2750.0f, 0.0f, 750.0f),
        QVector3D(1950.0f, 0.0f, 1200.0f),
        QVector3D(2750.0f, 0.0f, 1200.0f)
    };
    std::shuffle(storageAnchors.begin(), storageAnchors.end(), *QRandomGenerator::global());
    for (int i = 0; i < storageDroneCount && i < storageAnchors.size(); ++i) {
        bool canShoot = (i % 2 == 1);
        enemyManager->spawnDrone(storageAnchors[i], canShoot);
    }

    auto anchors = LevelData::getLevel1DynamicSpawnAnchors();
    if (anchors.isEmpty()) return;

    // Roll random count 2 to 4 active roaming enemies in other sectors
    int count = QRandomGenerator::global()->bounded(2, 5);

    QList<int> indices;
    for (int i = 0; i < anchors.size(); ++i) {
        QVector3D anc = anchors[i];
        // Exclude all anchors in Sector K3 (cols 5..15, rows 6..17)
        if (anc.x() >= 450.0f && anc.x() <= 1600.0f && anc.z() >= 550.0f && anc.z() <= 1800.0f) continue;
        // Exclude Key 1 chamber anchors since Key 1 has guaranteed 3-4 drones spawned above
        if (anc.x() < 1400.0f && anc.z() > 2700.0f && anc.z() < 3600.0f) continue;
        // Exclude Storage Room anchors (handled above)
        if (anc.x() >= 1700.0f && anc.x() <= 3100.0f && anc.z() >= 600.0f && anc.z() <= 1400.0f) continue;
        indices.append(i);
    }
    std::shuffle(indices.begin(), indices.end(), *QRandomGenerator::global());

    for (int i = 0; i < count && i < indices.size(); ++i) {
        QVector3D pos = anchors[indices[i]];
        int roll = QRandomGenerator::global()->bounded(100);
        if (roll < 60) {
            // Blue Shock Drone (melee/flying, canShoot = false)
            enemyManager->spawnDrone(pos, false);
        } else if (roll < 90) {
            // Red Ranged Drone (canShoot = true)
            enemyManager->spawnDrone(pos, true);
        } else {
            // Red Sentinel (mech)
            enemyManager->spawnSentinel(pos);
        }
    }
    qDebug() << "[LevelManager] Level 1 dynamically spawned" << k1DroneCount << "drones in Key 1 room, 2 Sentinels guarding Key 3, plus" << count << "roaming enemies.";
}
