"""
Verification script for all three multiplayer synchronization fixes in VANGUARD:
1. 180-degree player facing & vertical pitch alignment (SurvivorModel.qml)
2. Multi-player Host Enemy AI targeting, enemy_shoot / player_damaged sync, and Client-to-Host enemy_hit
3. Full physical 3D world state sync (doors, puzzles, relays, laser cages, all pickups, and 5 Hz snapshot reconciliation)
"""
import os
import sys


def read_text(path):
    assert os.path.exists(path), f"Missing file: {path}"
    with open(path, "r", encoding="utf-8", errors="ignore") as f:
        return f.read()


def check_patterns(label, path, patterns):
    text = read_text(path)
    missing = [p for p in patterns if p not in text]
    if missing:
        print(f"[-] FAIL: {label} ({path}) missing:")
        for m in missing:
            print(f"    - {m}")
        return False
    print(f"[+] PASS: {label} ({len(patterns)} checks)")
    return True


def main():
    ok = True

    # 1. SurvivorModel 180-degree facing & pitch verification
    ok &= check_patterns(
        "1. SurvivorModel 180-deg Facing & Pitch",
        "qml/SurvivorModel.qml",
        [
            "eulerRotation.y: 180.0 - root.yaw",
            "-root.pitch * 0.65",
            "(-root.pitch * 0.8 - 25.0)",
            "eulerRotation.x: 160.0",
            "position: Qt.vector3d(-6, -24, 6)",
        ],
    )

    sm_text = read_text("qml/SurvivorModel.qml")
    if "eulerRotation.y: root.yaw\n" in sm_text:
        print("[-] FAIL: Old un-inverted eulerRotation.y: root.yaw still present in SurvivorModel.qml")
        ok = False
    else:
        print("[+] PASS: Old un-inverted eulerRotation.y: root.yaw removed")

    # 2. Multi-player Enemy AI, Enemy Attacks & Client-to-Host enemy_hit
    ok &= check_patterns(
        "2a. NetworkManager.h multiplayer combat packets",
        "src/NetworkManager.h",
        [
            "struct RemotePlayerState {",
            "QList<RemotePlayerState> remotePlayerStateList() const { return m_remotePlayerStates.values(); }",
            "Q_INVOKABLE void sendDoorToggle(int doorId, bool isOpen);",
            "Q_INVOKABLE void sendPickupTaken(const QString &category, int pickupId);",
            "Q_INVOKABLE void sendEnemyHit(int enemyIndex, float damage, bool isHeadshot = false);",
            "Q_INVOKABLE void broadcastEnemyShoot(int enemyId, float fx, float fy, float fz,",
            "Q_INVOKABLE void sendPlayerDamaged(int targetId, int damage, float sourceX, float sourceZ);",
            "Q_PROPERTY(int myPlayerId READ localPlayerId NOTIFY localPlayerIdChanged)",
            "void playerDamaged(int targetId, int damage, float sourceX, float sourceZ);",
            "void remotePickupTaken(const QString &category, int pickupId);",
            "void remoteEnemyHitReceived(int enemyIndex, int damage, bool isHeadshot, int attackerId);",
            "void remoteEnemyShootReceived(int enemyId, const QVector3D &from, const QVector3D &targetPos, bool didHit);",
            "void remotePlayerDamaged(int targetId, int damage, float sourceX, float sourceZ);",
        ],
    )

    ok &= check_patterns(
        "2b. NetworkManager.cpp packet handling",
        "src/NetworkManager.cpp",
        [
            "QStringLiteral(\"door_toggle\")",
            "QStringLiteral(\"pickup_taken\")",
            "QStringLiteral(\"enemy_hit\")",
            "QStringLiteral(\"enemy_shoot\")",
            "QStringLiteral(\"player_damaged\")",
            "json[QStringLiteral(\"attackerId\")] = m_localPlayerId;",
            "emit remoteEnemyHitReceived(",
            "emit remotePlayerDamaged(",
            "emit remoteEnemyShootReceived(",
        ],
    )

    ok &= check_patterns(
        "2c. Enemy.h & Enemy.cpp multi-target AI & remote interpolation",
        "src/Enemy.h",
        [
            "struct TargetInfo {",
            "void updateWithTargets(float deltaTime, const QList<TargetInfo> &targets,",
            "Q_INVOKABLE void engageTargetFrom(int attackerId, const QVector3D &targetPos);",
            "Q_INVOKABLE void syncRemoteExtended(",
            "Q_INVOKABLE void triggerRemoteMuzzleFlash();",
            "Q_INVOKABLE void deactivateRemote();",
            "void interpolateRemote(float deltaTime);",
            "void attackedRemotePlayer(int targetPlayerId, int damage, float sourceX, float sourceZ);",
        ],
    )

    ok &= check_patterns(
        "2d. EnemyManager.h & EnemyManager.cpp authoritative vs Client mode",
        "src/EnemyManager.h",
        [
            "Q_PROPERTY(bool isAuthoritative READ isAuthoritative WRITE setAuthoritative NOTIFY authoritativeChanged)",
            "Q_INVOKABLE void updateAllMultiplayer(float deltaTime, const QVector3D &playerPos,",
            "Q_INVOKABLE void updateRemoteEnemies(float deltaTime, const QVector3D &playerPos);",
            "Q_INVOKABLE void reportClientHit(Enemy *e, int damage, bool isHeadshot);",
            "void clientEnemyHit(int index, int damage, bool isHeadshot);",
            "void remotePlayerAttacked(int targetPlayerId, int damage, float sourceX, float sourceZ);",
            "void enemyBulletFiredWithId(int enemyId, const QVector3D &from, const QVector3D &targetPos, bool didHit);",
        ],
    )

    ok &= check_patterns(
        "2e. Sniper client-no-local-kill guard",
        "src/Sniper.cpp",
        [
            "enemyManager->isAuthoritative()",
            "enemyManager->reportClientHit(hitEnemy, damage, isHeadshot);",
        ],
    )
    ok &= check_patterns(
        "2f. HeavyWeapon client-no-local-kill guard",
        "src/HeavyWeapon.cpp",
        [
            "enemyManager->isAuthoritative()",
            "enemyManager->reportClientHit(hitEnemy, dmg, isHeadshot);",
        ],
    )
    ok &= check_patterns(
        "2g. Shotgun client-no-local-kill guard",
        "src/Shotgun.cpp",
        [
            "enemyManager->isAuthoritative()",
            "enemyManager->reportClientHit(hitEnemy, damage, isHeadshot);",
        ],
    )

    # 3. Full Physical 3D World State Sync & Door / Pickup / Puzzle reconciliation
    ok &= check_patterns(
        "3a. Door::tryOpen / LevelManager remote reconciliation",
        "src/LevelManager.h",
        [
            "Q_PROPERTY(bool shotgunCollected READ isShotgunCollected NOTIFY shotgunCollectedChanged)",
            "Q_INVOKABLE bool setDoorOpenRemote(int index, bool open);",
            "Q_INVOKABLE void reconcileDoorState(int index, bool shouldBeOpen);",
            "Q_INVOKABLE void markAmmoTileConsumed(int tileKey);",
            "Q_INVOKABLE QVariantList consumedAmmoTiles() const;",
            "Q_INVOKABLE void setHeavyWeaponCollected(bool collected);",
            "Q_INVOKABLE void setShotgunCollected(bool collected);",
            "Q_INVOKABLE void markShotgunAmmoConsumed(int index);",
            "Q_INVOKABLE bool collectKeyRemote(int keyIndex);",
            "Q_INVOKABLE bool destroyRelayRemote(int index);",
            "Q_INVOKABLE void reconcileRelays(const QVariantList &destroyedIndices, bool laserCageActive);",
            "void ammoTileKeyCollected(int tileKey);",
        ],
    )

    ok &= check_patterns(
        "3b. LevelManager.cpp Door override fix (tryOpen(true))",
        "src/LevelManager.cpp",
        [
            "exitDoor->tryOpen(true);",
            "d->tryOpen(true);",
            "emit ammoTileKeyCollected(",
        ],
    )

    ok &= check_patterns(
        "3c. Main.qml full multiplayer wiring & read-only player.isDead fix",
        "qml/Main.qml",
        [
            "onRemotePickupTaken:",
            "onRemoteEnemyHitReceived:",
            "onRemoteEnemyShootReceived:",
            "onRemotePlayerDamaged:",
            "onPlayerDamaged:",
            "if (networkManager.isHost) return",
            "var rpPos = Qt.vector3d(rp.x, rp.y, rp.z)",
            "levelManager.isInLoadingBay(lbp.x, lbp.z)",
            "[MP-HOST]",
            "[MP-CLIENT]",
            "sendPickupBroadcast(",
            "broadcastEnemiesNow()",
            "networkManager.sendDoorToggle(di, wantOpen)",
            "enemyManager.updateAllMultiplayer(frameTime, player.position, player, gameManager, root.playerIsDowned)",
            "enemyManager.updateRemoteEnemies(frameTime, player.position)",
            "isAuthoritative: !networkManager || !networkManager.isMultiplayer || networkManager.isHost",
            "root.spectatorCameraRot = Qt.vector3d(remSpectate[spi].pitch, -remSpectate[spi].yaw, 0)",
        ],
    )

    main_text = read_text("qml/Main.qml")
    if "player.isDead = " in main_text:
        print("[-] FAIL: Read-only player.isDead assignment still present in Main.qml")
        ok = False
    else:
        print("[+] PASS: No invalid player.isDead assignment in Main.qml")

    if "sendEnemyDamage(" in main_text:
        print("[-] FAIL: Obsolete sendEnemyDamage call still present in Main.qml")
        ok = False
    else:
        print("[+] PASS: No obsolete sendEnemyDamage calls in Main.qml")

    if "rp.position" in main_text or "lbp.position" in main_text:
        print("[-] FAIL: Broken .position lookup on remotePlayers QVariantMap still present in Main.qml")
        ok = False
    else:
        print("[+] PASS: No broken .position lookup on remotePlayers in Main.qml")

    lv_text = read_text("qml/LevelView.qml")
    if "isKeyCollected(" in lv_text:
        print("[-] FAIL: Broken isKeyCollected() call still present in LevelView.qml")
        ok = False
    else:
        print("[+] PASS: No broken isKeyCollected() calls in LevelView.qml")

    ok &= check_patterns(
        "3d. LevelView.qml TaskArrow property fixes",
        "qml/LevelView.qml",
        [
            "root.puzzleManager && root.puzzleManager.powerSolved",
            "root.levelManager.laserCageActive",
            "levelManager.hasKey(3)",
        ],
    )

    if ok:
        print("\n=== ALL MULTIPLAYER FULL SYNC VERIFICATION CHECKS PASSED! ===")
        return 0
    else:
        print("\n=== SOME CHECKS FAILED! ===")
        return 1


if __name__ == "__main__":
    sys.exit(main())
