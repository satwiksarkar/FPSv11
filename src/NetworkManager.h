#pragma once

#include <QObject>
#include <QUdpSocket>
#include <QHostAddress>
#include <QTimer>
#include <QVariantList>
#include <QVariantMap>
#include <QVector3D>
#include <QJsonObject>
#include <QJsonDocument>
#include <QJsonArray>
#include <QNetworkInterface>
#include <QRandomGenerator>
#include <QDateTime>
#include <qqmlintegration.h>

class NetworkManager : public QObject
{
    Q_OBJECT
    QML_ELEMENT

    Q_PROPERTY(bool isMultiplayer READ isMultiplayer NOTIFY isMultiplayerChanged)
    Q_PROPERTY(bool isHost READ isHost NOTIFY isHostChanged)
    Q_PROPERTY(int localPlayerId READ localPlayerId NOTIFY localPlayerIdChanged)
    Q_PROPERTY(int myPlayerId READ localPlayerId NOTIFY localPlayerIdChanged)
    Q_PROPERTY(int playerCount READ playerCount NOTIFY playerCountChanged)
    Q_PROPERTY(QString lobbyCode READ lobbyCode NOTIFY lobbyCodeChanged)
    Q_PROPERTY(QString hostAddress READ hostAddress NOTIFY hostAddressChanged)
    Q_PROPERTY(QString statusMessage READ statusMessage NOTIFY statusMessageChanged)
    Q_PROPERTY(bool inLobby READ inLobby NOTIFY inLobbyChanged)
    Q_PROPERTY(bool gameStarted READ gameStarted NOTIFY gameStartedChanged)
    Q_PROPERTY(QVariantList players READ players NOTIFY playersChanged)
    Q_PROPERTY(QVariantList remotePlayers READ remotePlayers NOTIFY remotePlayersChanged)
    Q_PROPERTY(QVariantList discoveredLobbies READ discoveredLobbies NOTIFY discoveredLobbiesChanged)

public:
    struct RemotePlayerState {
        int id;
        QString name;
        QString colorHex;
        float x;
        float y;
        float z;
        float yaw;
        float pitch;
        bool isMoving;
        bool isShooting;
        bool isCrouching;
        bool isDead;
        bool isDowned;
        int health;
        int weaponIndex;
        qint64 lastUpdateMs;
    };

    explicit NetworkManager(QObject *parent = nullptr);
    ~NetworkManager() override;

    bool isMultiplayer() const { return m_isMultiplayer; }
    bool isHost() const { return m_isHost; }
    int localPlayerId() const { return m_localPlayerId; }
    int playerCount() const { return m_players.size(); }
    QString lobbyCode() const { return m_lobbyCode; }
    QString hostAddress() const { return m_hostAddress; }
    QString statusMessage() const { return m_statusMessage; }
    bool inLobby() const { return m_inLobby; }
    bool gameStarted() const { return m_gameStarted; }
    QVariantList players() const;
    QVariantList remotePlayers() const;
    QList<RemotePlayerState> remotePlayerStateList() const { return m_remotePlayerStates.values(); }
    QVariantList discoveredLobbies() const;

    Q_INVOKABLE void hostLobby();
    Q_INVOKABLE void joinLobby(const QString &codeOrAddress);
    Q_INVOKABLE void leaveLobby();
    Q_INVOKABLE void startMultiplayerGame(int levelIndex);
    Q_INVOKABLE void refreshLobbies();

    // In-game state sending
    Q_INVOKABLE void sendLocalPlayerState(float x, float y, float z, float yaw, float pitch,
                                          bool isMoving, bool isShooting, bool isCrouching, bool isDead,
                                          int health, int weaponIndex, bool isDowned = false);
    Q_INVOKABLE void sendShootEvent(const QVector3D &from, const QVector3D &dir, int weaponIndex);
    Q_INVOKABLE void sendKeyCollected(int keyIndex, const QString &keyName);
    Q_INVOKABLE void sendDoorState(int doorId, bool open);
    Q_INVOKABLE void sendDoorToggle(int doorId, bool isOpen);
    Q_INVOKABLE void sendPickupTaken(const QString &category, int pickupId);
    Q_INVOKABLE void sendEnemyHit(int enemyIndex, float damage, bool isHeadshot = false);
    Q_INVOKABLE void sendLevelAdvance(int nextLevel);

    // Host-Authoritative Synchronization
    Q_INVOKABLE void broadcastEnemiesSync(const QJsonArray &enemies);
    Q_INVOKABLE void broadcastEnemyShoot(int enemyId, float fx, float fy, float fz,
                                           float tx, float ty, float tz, bool didHit);
    Q_INVOKABLE void sendPlayerDamaged(int targetId, int damage, float sourceX, float sourceZ);
    Q_INVOKABLE void broadcastWorldSnapshot(const QJsonObject &snapshot);
    Q_INVOKABLE void sendWorldEvent(const QString &category, int entityId, int state);
    Q_INVOKABLE void sendReviveProgress(int targetId, float progress);
    Q_INVOKABLE void sendPlayerRevived(int targetId);
    Q_INVOKABLE void broadcastMissionFailed(const QString &reason);
    Q_INVOKABLE void broadcastFloorComplete(int nextLevel);
    Q_INVOKABLE void sendElevatorStatus(int inElevatorCount, int neededCount);

signals:
    void isMultiplayerChanged();
    void isHostChanged();
    void localPlayerIdChanged();
    void playerCountChanged();
    void lobbyCodeChanged();
    void hostAddressChanged();
    void statusMessageChanged();
    void inLobbyChanged();
    void gameStartedChanged();
    void playersChanged();
    void remotePlayersChanged();
    void discoveredLobbiesChanged();

    // In-game events received from peers
    void remotePlayerShotFired(int playerId, const QVector3D &from, const QVector3D &dir, int weaponIndex);
    void remoteKeyCollected(int keyIndex, const QString &keyName);
    void remoteDoorTriggered(int doorId, bool open);
    void remotePickupTaken(const QString &category, int pickupId);
    void remoteEnemyDamaged(int enemyIndex, float damage);
    void remoteEnemyHitReceived(int enemyIndex, int damage, bool isHeadshot, int attackerId);
    void remoteEnemyShootReceived(int enemyId, const QVector3D &from, const QVector3D &targetPos, bool didHit);
    void remotePlayerDamaged(int targetId, int damage, float sourceX, float sourceZ);
    void playerDamaged(int targetId, int damage, float sourceX, float sourceZ);
    void gameStartRequested(int levelIndex);
    void levelAdvanceRequested(int nextLevel);

    // Host-Authoritative sync signals
    void remoteEnemiesSynced(const QJsonArray &enemies);
    void remoteWorldSnapshotReceived(const QJsonObject &snapshot);
    void remoteWorldEventReceived(const QString &category, int entityId, int state);
    void remoteReviveProgress(int reviverId, int targetId, float progress);
    void remotePlayerRevived(int targetId);
    void remoteMissionFailed(const QString &reason);
    void remoteFloorComplete(int nextLevel);
    void remoteElevatorStatus(int inElevatorCount, int neededCount);

private slots:
    void onSocketReadyRead();
    void onBeaconTimer();
    void onPruneLobbiesTimer();

private:
    struct Peer {
        int id;
        QString name;
        QString colorHex;
        QHostAddress address;
        quint16 port;
        bool isHost;
        bool isReady;
        qint64 lastSeenMs;
    };

    struct DiscoveredLobby {
        QString code;
        QHostAddress address;
        quint16 port;
        QString name;
        int playerCount;
        int maxPlayers;
        qint64 lastHeardMs;
    };

    void processDatagram(const QByteArray &data, const QHostAddress &sender, quint16 senderPort);
    void sendJsonTo(const QJsonObject &json, const QHostAddress &target, quint16 port);
    void broadcastJson(const QJsonObject &json, quint16 port);
    void sendToAllClients(const QJsonObject &json);
    QString findLocalIpAddress() const;
    static QString playerColorForId(int id);
    void resetState();

    QUdpSocket *m_socket;
    QUdpSocket *m_broadcastSocket;
    QTimer *m_beaconTimer;
    QTimer *m_pruneTimer;

    bool m_isMultiplayer;
    bool m_isHost;
    int m_localPlayerId;
    QString m_lobbyCode;
    QString m_hostAddress;
    quint16 m_hostPort;
    quint16 m_listenPort;
    QString m_statusMessage;
    bool m_inLobby;
    bool m_gameStarted;

    QList<Peer> m_players;
    QMap<int, RemotePlayerState> m_remotePlayerStates;
    QMap<QString, DiscoveredLobby> m_discoveredLobbies;

    static constexpr quint16 DEFAULT_PORT = 45454;
};
