import os
import sys

def check_file_contains(filepath, patterns, label):
    if not os.path.exists(filepath):
        print(f"[-] FAIL: File not found {filepath}")
        return False
    with open(filepath, "r", encoding="utf-8", errors="ignore") as f:
        content = f.read()
    
    missing = []
    for pat in patterns:
        if pat not in content:
            missing.append(pat)
    
    if missing:
        print(f"[-] FAIL: {label} missing patterns:")
        for m in missing:
            print(f"    - {m}")
        return False
    else:
        print(f"[+] PASS: {label} ({len(patterns)} assertions)")
        return True

def main():
    success = True

    # 1. NetworkManager.h & .cpp
    nm_patterns = [
        "void broadcastEnemiesSync(const QJsonArray &enemies);",
        "void broadcastWorldSnapshot(const QJsonObject &snapshot);",
        "void sendWorldEvent(const QString &category, int entityId, int state);",
        "void sendReviveProgress(int targetId, float progress);",
        "void sendPlayerRevived(int targetId);",
        "void broadcastMissionFailed(const QString &reason);",
        "void broadcastFloorComplete(int nextLevel);",
        "void sendElevatorStatus(int inElevatorCount, int neededCount);",
        "void remoteEnemiesSynced(const QJsonArray &enemies);",
        "void remoteWorldEventReceived(const QString &category, int entityId, int state);",
        "void remoteWorldSnapshotReceived(const QJsonObject &snapshot);",
        "void remoteReviveProgress(int reviverId, int targetId, float progress);",
        "void remotePlayerRevived(int targetId);",
        "void remoteMissionFailed(const QString &reason);",
        "void remoteFloorComplete(int nextLevel);",
        "void remoteElevatorStatus(int inElevatorCount, int neededCount);",
        "bool isDowned;"
    ]
    if not check_file_contains("src/NetworkManager.h", nm_patterns, "NetworkManager.h"):
        success = False

    nm_cpp_patterns = [
        "\"enemies_sync\"",
        "\"world_snapshot\"",
        "\"world_event\"",
        "\"revive_progress\"",
        "\"player_revived\"",
        "\"mission_failed\"",
        "\"floor_complete\"",
        "\"elevator_status\"",
        "\"enemy_hit\"",
        "m[QStringLiteral(\"isDowned\")] = s.isDowned;"
    ]
    if not check_file_contains("src/NetworkManager.cpp", nm_cpp_patterns, "NetworkManager.cpp"):
        success = False

    # 2. Enemy & EnemyManager
    enemy_patterns = [
        "Q_INVOKABLE void syncRemoteState(const QVector3D &pos, float rotY, int hp, bool isDead);"
    ]
    if not check_file_contains("src/Enemy.h", enemy_patterns, "Enemy.h"):
        success = False

    em_patterns = [
        "Q_INVOKABLE int indexOfEnemy(Enemy *e) const;",
        "Q_INVOKABLE void updateNearestEnemy(const QVector3D &playerPos);",
        "void enemyDamaged(int index, int damage, bool isHeadshot);"
    ]
    if not check_file_contains("src/EnemyManager.h", em_patterns, "EnemyManager.h"):
        success = False

    # 3. LevelManager & PuzzleManager
    lm_patterns = [
        "Q_INVOKABLE void setLaserCageActive(bool active);",
        "Q_INVOKABLE void setOverrideCodeSolved(bool solved);",
        "void relayDestroyed(int index);"
    ]
    if not check_file_contains("src/LevelManager.h", lm_patterns, "LevelManager.h"):
        success = False

    pm_patterns = [
        "Q_INVOKABLE void setCraneSolved(bool solved);",
        "Q_INVOKABLE void setSecuritySolved(bool solved);",
        "Q_INVOKABLE void setCoolantSolved(bool solved);"
    ]
    if not check_file_contains("src/PuzzleManager.h", pm_patterns, "PuzzleManager.h"):
        success = False

    # 4. SurvivorModel.qml
    survivor_patterns = [
        "property bool isDowned: false",
        "overheadTag",
        "characterRig"
    ]
    if not check_file_contains("qml/SurvivorModel.qml", survivor_patterns, "SurvivorModel.qml"):
        success = False

    # 5. Main.qml
    main_patterns = [
        "property bool playerIsDowned: false",
        "property real bleedoutTimer: 30.0",
        "property real reviveProgress: 0.0",
        "property int elevatorInCount: 0",
        "property int elevatorNeededCount: 1",
        "property string elevatorPromptText: \"\"",
        "property vector3d spectatorCameraPos:",
        "function allPickupsList()",
        "id: hostEnemySyncTimer",
        "interval: 50",
        "id: hostWorldSnapshotTimer",
        "interval: 200",
        "onRemoteEnemiesSynced:",
        "onRemoteWorldEventReceived:",
        "onRemoteWorldSnapshotReceived:",
        "onRemoteReviveProgress:",
        "onRemotePlayerRevived:",
        "onRemoteMissionFailed:",
        "onRemoteFloorComplete:",
        "onRemoteElevatorStatus:",
        "isDowned: modelData.isDowned",
        "position: root.playerIsDowned ? Qt.vector3d(player.position.x, player.position.y + 18, player.position.z)",
        "networkManager.sendLocalPlayerState(",
        "enemyManager.updateAll(frameTime, player.position, player, gameManager)",
        "enemyManager.updateNearestEnemy(player.position)",
        "levelManager.checkStorageAmbush(player.position, enemyManager)",
        "HOLD TO REVIVE SQUADMATE",
        "DOWNED! BLEEDING OUT"
    ]
    if not check_file_contains("qml/Main.qml", main_patterns, "Main.qml"):
        success = False

    print("\n" + "="*50)
    if success:
        print("ALL HOST-AUTHORITATIVE & CO-OP VERIFICATIONS PASSED!")
        sys.exit(0)
    else:
        print("SOME VERIFICATIONS FAILED!")
        sys.exit(1)

if __name__ == "__main__":
    main()
