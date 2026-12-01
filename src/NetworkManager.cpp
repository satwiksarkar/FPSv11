#include "NetworkManager.h"
#include <QDebug>
#include <QNetworkDatagram>

NetworkManager::NetworkManager(QObject *parent)
    : QObject(parent)
    , m_socket(new QUdpSocket(this))
    , m_broadcastSocket(new QUdpSocket(this))
    , m_beaconTimer(new QTimer(this))
    , m_pruneTimer(new QTimer(this))
    , m_isMultiplayer(false)
    , m_isHost(false)
    , m_localPlayerId(1)
    , m_hostPort(DEFAULT_PORT)
    , m_listenPort(DEFAULT_PORT)
    , m_statusMessage(QStringLiteral("Ready for solo or multiplayer deployment."))
    , m_inLobby(false)
    , m_gameStarted(false)
{
    connect(m_socket, &QUdpSocket::readyRead, this, &NetworkManager::onSocketReadyRead);
    connect(m_beaconTimer, &QTimer::timeout, this, &NetworkManager::onBeaconTimer);
    connect(m_pruneTimer, &QTimer::timeout, this, &NetworkManager::onPruneLobbiesTimer);

    m_pruneTimer->start(2000);

    // Initial passive bind for LAN broadcast listening
    m_listenPort = DEFAULT_PORT;
    if (!m_socket->bind(QHostAddress::AnyIPv4, m_listenPort, QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint)) {
        m_listenPort = DEFAULT_PORT + 1;
        m_socket->bind(QHostAddress::AnyIPv4, m_listenPort, QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint);
    }
}

NetworkManager::~NetworkManager()
{
    leaveLobby();
}

QString NetworkManager::playerColorForId(int id)
{
    switch (id) {
    case 1: return QStringLiteral("#00A8FF"); // Player 1: Tactical Blue
    case 2: return QStringLiteral("#FF9900"); // Player 2: Tactical Orange
    case 3: return QStringLiteral("#2ECC71"); // Player 3: Tactical Green
    case 4: return QStringLiteral("#E74C3C"); // Player 4: Tactical Red
    default: return QStringLiteral("#D8E8FF");
    }
}

QString NetworkManager::findLocalIpAddress() const
{
    const QList<QHostAddress> allAddresses = QNetworkInterface::allAddresses();
    for (const QHostAddress &address : allAddresses) {
        if (address.protocol() == QAbstractSocket::IPv4Protocol &&
            address != QHostAddress::LocalHost &&
            !address.isLoopback() &&
            address.toString().startsWith(QStringLiteral("192.168.")) ||
            address.toString().startsWith(QStringLiteral("10.")) ||
            address.toString().startsWith(QStringLiteral("172."))) {
            return address.toString();
        }
    }
    // Fallback to loopback
    return QStringLiteral("127.0.0.1");
}

void NetworkManager::resetState()
{
    m_beaconTimer->stop();
    m_players.clear();
    m_remotePlayerStates.clear();
    m_isMultiplayer = false;
    m_isHost = false;
    m_inLobby = false;
    m_gameStarted = false;
    m_localPlayerId = 1;
    m_lobbyCode.clear();
    m_hostAddress.clear();

    emit isMultiplayerChanged();
    emit isHostChanged();
    emit localPlayerIdChanged();
    emit inLobbyChanged();
    emit gameStartedChanged();
    emit lobbyCodeChanged();
    emit hostAddressChanged();
    emit playersChanged();
    emit remotePlayersChanged();
    emit playerCountChanged();
}

void NetworkManager::hostLobby()
{
    resetState();

    // Rebind socket to DEFAULT_PORT or next available
    m_socket->close();
    m_listenPort = DEFAULT_PORT;
    int attempts = 0;
    while (!m_socket->bind(QHostAddress::AnyIPv4, m_listenPort, QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint) && attempts < 10) {
        m_listenPort++;
        attempts++;
    }

    m_isMultiplayer = true;
    m_isHost = true;
    m_localPlayerId = 1;
    m_inLobby = true;
    m_gameStarted = false;

    // Generate 4-digit numeric code
    int codeNum = QRandomGenerator::global()->bounded(1000, 9999);
    m_lobbyCode = QString::number(codeNum);
    m_hostAddress = findLocalIpAddress();
    m_hostPort = m_listenPort;

    // Add local host peer
    Peer hostPeer;
    hostPeer.id = 1;
    hostPeer.name = QStringLiteral("Survivor 1 (Host)");
    hostPeer.colorHex = playerColorForId(1);
    hostPeer.address = QHostAddress::LocalHost;
    hostPeer.port = m_listenPort;
    hostPeer.isHost = true;
    hostPeer.isReady = true;
    hostPeer.lastSeenMs = QDateTime::currentMSecsSinceEpoch();
    m_players.append(hostPeer);

    m_statusMessage = QStringLiteral("Lobby created. Share Code [%1] with local players.").arg(m_lobbyCode);

    emit isMultiplayerChanged();
    emit isHostChanged();
    emit localPlayerIdChanged();
    emit lobbyCodeChanged();
    emit hostAddressChanged();
    emit statusMessageChanged();
    emit inLobbyChanged();
    emit gameStartedChanged();
    emit playersChanged();
    emit playerCountChanged();

    // Start LAN broadcast beacon (every 1 second)
    m_beaconTimer->start(1000);
    onBeaconTimer();

    qDebug() << "[NetworkManager] Hosted lobby code:" << m_lobbyCode << "on IP:" << m_hostAddress << "Port:" << m_listenPort;
}

void NetworkManager::joinLobby(const QString &codeOrAddress)
{
    QString trimmed = codeOrAddress.trimmed();
    if (trimmed.isEmpty()) {
        m_statusMessage = QStringLiteral("Please enter a lobby code or host IP.");
        emit statusMessageChanged();
        return;
    }

    resetState();

    // Rebind client to an available dynamic port
    m_socket->close();
    m_listenPort = 45460;
    while (!m_socket->bind(QHostAddress::AnyIPv4, m_listenPort, QUdpSocket::ShareAddress | QUdpSocket::ReuseAddressHint)) {
        m_listenPort++;
    }

    m_isMultiplayer = true;
    m_isHost = false;
    emit isMultiplayerChanged();
    emit isHostChanged();

    // Check if entered code matches a discovered lobby
    for (const auto &lobby : m_discoveredLobbies) {
        if (lobby.code.compare(trimmed, Qt::CaseInsensitive) == 0) {
            m_hostAddress = lobby.address.toString();
            m_hostPort = lobby.port;
            m_lobbyCode = lobby.code;
            break;
        }
    }

    // If not found in discovered list, check if it's direct IP (e.g. 192.168.x.x, 127.0.0.1, or localhost)
    if (m_hostAddress.isEmpty()) {
        if (trimmed.contains(QLatin1Char('.')) || trimmed.compare(QStringLiteral("localhost"), Qt::CaseInsensitive) == 0) {
            QString ip = (trimmed.compare(QStringLiteral("localhost"), Qt::CaseInsensitive) == 0) ? QStringLiteral("127.0.0.1") : trimmed;
            quint16 port = DEFAULT_PORT;
            if (ip.contains(QLatin1Char(':'))) {
                QStringList parts = ip.split(QLatin1Char(':'));
                ip = parts[0];
                port = parts[1].toUShort();
            }
            m_hostAddress = ip;
            m_hostPort = port;
            m_lobbyCode = QStringLiteral("LAN");
        } else {
            // It's a code, broadcast query across LAN
            m_lobbyCode = trimmed;
            QJsonObject queryObj;
            queryObj[QStringLiteral("type")] = QStringLiteral("query_lobby");
            queryObj[QStringLiteral("code")] = trimmed;
            broadcastJson(queryObj, DEFAULT_PORT);
            m_statusMessage = QStringLiteral("Searching local network for lobby [%1]...").arg(trimmed);
            emit statusMessageChanged();
            return;
        }
    }

    m_statusMessage = QStringLiteral("Connecting to host at %1:%2...").arg(m_hostAddress).arg(m_hostPort);
    emit statusMessageChanged();

    // Send join request to host
    QJsonObject joinReq;
    joinReq[QStringLiteral("type")] = QStringLiteral("join_req");
    joinReq[QStringLiteral("name")] = QStringLiteral("Survivor");
    sendJsonTo(joinReq, QHostAddress(m_hostAddress), m_hostPort);

    qDebug() << "[NetworkManager] Sending join request to" << m_hostAddress << ":" << m_hostPort;
}

void NetworkManager::leaveLobby()
{
    if (m_isMultiplayer && !m_players.isEmpty()) {
        QJsonObject leaveMsg;
        leaveMsg[QStringLiteral("type")] = QStringLiteral("leave");
        leaveMsg[QStringLiteral("id")] = m_localPlayerId;
        if (m_isHost) {
            sendToAllClients(leaveMsg);
        } else if (!m_hostAddress.isEmpty()) {
            sendJsonTo(leaveMsg, QHostAddress(m_hostAddress), m_hostPort);
        }
    }

    resetState();
    m_statusMessage = QStringLiteral("Returned to solo deployment.");
    emit statusMessageChanged();
}

void NetworkManager::startMultiplayerGame(int levelIndex)
{
    if (!m_isHost || !m_inLobby) return;

    m_gameStarted = true;
    emit gameStartedChanged();

    QJsonObject startMsg;
    startMsg[QStringLiteral("type")] = QStringLiteral("game_start");
    startMsg[QStringLiteral("level")] = levelIndex;
    startMsg[QStringLiteral("playerCount")] = m_players.size();
    sendToAllClients(startMsg);

    emit gameStartRequested(levelIndex);
    qDebug() << "[NetworkManager] Host initiated game start for Level:" << levelIndex << "Players:" << m_players.size();
}

void NetworkManager::refreshLobbies()
{
    // Broadcast discover ping
    QJsonObject pingObj;
    pingObj[QStringLiteral("type")] = QStringLiteral("ping_lobbies");
    broadcastJson(pingObj, DEFAULT_PORT);
}

void NetworkManager::onBeaconTimer()
{
    if (!m_isHost || !m_inLobby) return;

    QJsonObject beacon;
    beacon[QStringLiteral("type")] = QStringLiteral("beacon");
    beacon[QStringLiteral("code")] = m_lobbyCode;
    beacon[QStringLiteral("port")] = m_listenPort;
    beacon[QStringLiteral("players")] = m_players.size();
    beacon[QStringLiteral("max")] = 4;
    beacon[QStringLiteral("name")] = QStringLiteral("VANGUARD SQUAD // %1").arg(m_lobbyCode);

    broadcastJson(beacon, DEFAULT_PORT);
    if (m_listenPort != DEFAULT_PORT) {
        broadcastJson(beacon, m_listenPort);
    }
}

void NetworkManager::onPruneLobbiesTimer()
{
    qint64 now = QDateTime::currentMSecsSinceEpoch();
    bool changed = false;

    // Prune discovered lobbies older than 4 seconds
    auto it = m_discoveredLobbies.begin();
    while (it != m_discoveredLobbies.end()) {
        if (now - it.value().lastHeardMs > 4000) {
            it = m_discoveredLobbies.erase(it);
            changed = true;
        } else {
            ++it;
        }
    }

    // Prune remote player positions if no packet received in 5 seconds
    auto pIt = m_remotePlayerStates.begin();
    while (pIt != m_remotePlayerStates.end()) {
        if (now - pIt.value().lastUpdateMs > 5000) {
            pIt = m_remotePlayerStates.erase(pIt);
            emit remotePlayersChanged();
        } else {
            ++pIt;
        }
    }

    if (changed) {
        emit discoveredLobbiesChanged();
    }
}

void NetworkManager::onSocketReadyRead()
{
    while (m_socket->hasPendingDatagrams()) {
        QNetworkDatagram datagram = m_socket->receiveDatagram();
        processDatagram(datagram.data(), datagram.senderAddress(), datagram.senderPort());
    }
}

void NetworkManager::processDatagram(const QByteArray &data, const QHostAddress &sender, quint16 senderPort)
{
    QJsonDocument doc = QJsonDocument::fromJson(data);
    if (!doc.isObject()) return;
    QJsonObject json = doc.object();
    QString type = json[QStringLiteral("type")].toString();

    // 1. Beacon from Host
    if (type == QStringLiteral("beacon")) {
        QString code = json[QStringLiteral("code")].toString();
        int count = json[QStringLiteral("players")].toInt(1);
        int max = json[QStringLiteral("max")].toInt(4);
        QString name = json[QStringLiteral("name")].toString();
        quint16 port = static_cast<quint16>(json[QStringLiteral("port")].toInt(DEFAULT_PORT));

        DiscoveredLobby dl;
        dl.code = code;
        dl.address = sender;
        dl.port = port;
        dl.name = name;
        dl.playerCount = count;
        dl.maxPlayers = max;
        dl.lastHeardMs = QDateTime::currentMSecsSinceEpoch();

        m_discoveredLobbies[code] = dl;
        emit discoveredLobbiesChanged();

        // If client is waiting for this specific code, connect now
        if (!m_isHost && !m_inLobby && m_isMultiplayer && m_lobbyCode == code) {
            m_hostAddress = sender.toString();
            m_hostPort = port;
            QJsonObject joinReq;
            joinReq[QStringLiteral("type")] = QStringLiteral("join_req");
            joinReq[QStringLiteral("name")] = QStringLiteral("Survivor");
            sendJsonTo(joinReq, sender, port);
        }
        return;
    }

    // 2. Query Lobby from Client
    if (type == QStringLiteral("query_lobby")) {
        if (m_isHost && m_inLobby && json[QStringLiteral("code")].toString() == m_lobbyCode) {
            // Immediate reply beacon directly to sender
            QJsonObject beacon;
            beacon[QStringLiteral("type")] = QStringLiteral("beacon");
            beacon[QStringLiteral("code")] = m_lobbyCode;
            beacon[QStringLiteral("port")] = m_listenPort;
            beacon[QStringLiteral("players")] = m_players.size();
            beacon[QStringLiteral("max")] = 4;
            beacon[QStringLiteral("name")] = QStringLiteral("VANGUARD SQUAD // %1").arg(m_lobbyCode);
            sendJsonTo(beacon, sender, senderPort);
        }
        return;
    }

    // 3. Join Request (Host side)
    if (type == QStringLiteral("join_req")) {
        if (!m_isHost || !m_inLobby) return;

        if (m_players.size() >= 4) {
            QJsonObject deny;
            deny[QStringLiteral("type")] = QStringLiteral("join_deny");
            deny[QStringLiteral("reason")] = QStringLiteral("Lobby is full (4/4 players).");
            sendJsonTo(deny, sender, senderPort);
            return;
        }

        int newId = m_players.size() + 1;
        Peer newPeer;
        newPeer.id = newId;
        newPeer.name = QStringLiteral("Survivor %1").arg(newId);
        newPeer.colorHex = playerColorForId(newId);
        newPeer.address = sender;
        newPeer.port = senderPort;
        newPeer.isHost = false;
        newPeer.isReady = true;
        newPeer.lastSeenMs = QDateTime::currentMSecsSinceEpoch();
        m_players.append(newPeer);

        emit playersChanged();
        emit playerCountChanged();

        // Send Ack to new client
        QJsonObject ack;
        ack[QStringLiteral("type")] = QStringLiteral("join_ack");
        ack[QStringLiteral("yourId")] = newId;
        ack[QStringLiteral("code")] = m_lobbyCode;
        ack[QStringLiteral("hostAddress")] = findLocalIpAddress();

        QJsonArray playerArr;
        for (const auto &p : m_players) {
            QJsonObject pObj;
            pObj[QStringLiteral("id")] = p.id;
            pObj[QStringLiteral("name")] = p.name;
            pObj[QStringLiteral("color")] = p.colorHex;
            pObj[QStringLiteral("isHost")] = p.isHost;
            pObj[QStringLiteral("isReady")] = p.isReady;
            playerArr.append(pObj);
        }
        ack[QStringLiteral("players")] = playerArr;
        sendJsonTo(ack, sender, senderPort);

        // Notify other clients about updated lobby
        QJsonObject lobbyUpdate;
        lobbyUpdate[QStringLiteral("type")] = QStringLiteral("lobby_update");
        lobbyUpdate[QStringLiteral("players")] = playerArr;
        sendToAllClients(lobbyUpdate);

        m_statusMessage = QStringLiteral("Survivor %1 joined fireteam! (%2/4)").arg(newId).arg(m_players.size());
        emit statusMessageChanged();
        qDebug() << "[NetworkManager] Client joined:" << sender << ":" << senderPort << "assigned ID:" << newId;
        return;
    }

    // 4. Join Ack (Client side)
    if (type == QStringLiteral("join_ack")) {
        m_localPlayerId = json[QStringLiteral("yourId")].toInt(2);
        m_lobbyCode = json[QStringLiteral("code")].toString();
        m_hostAddress = sender.toString();
        m_hostPort = senderPort;
        m_inLobby = true;
        m_gameStarted = false;

        m_players.clear();
        QJsonArray playerArr = json[QStringLiteral("players")].toArray();
        for (const auto &val : playerArr) {
            QJsonObject pObj = val.toObject();
            Peer p;
            p.id = pObj[QStringLiteral("id")].toInt();
            p.name = pObj[QStringLiteral("name")].toString();
            p.colorHex = pObj[QStringLiteral("color")].toString();
            p.isHost = pObj[QStringLiteral("isHost")].toBool();
            p.isReady = pObj[QStringLiteral("isReady")].toBool();
            m_players.append(p);
        }

        m_statusMessage = QStringLiteral("Joined fireteam as %1 (%2). Waiting for host to launch...").arg(m_players.last().name).arg(playerColorForId(m_localPlayerId));
        emit inLobbyChanged();
        emit localPlayerIdChanged();
        emit lobbyCodeChanged();
        emit hostAddressChanged();
        emit statusMessageChanged();
        emit playersChanged();
        emit playerCountChanged();
        qDebug() << "[NetworkManager] Joined lobby successfully as ID:" << m_localPlayerId;
        return;
    }

    // 5. Lobby Update (Client side)
    if (type == QStringLiteral("lobby_update")) {
        m_players.clear();
        QJsonArray playerArr = json[QStringLiteral("players")].toArray();
        for (const auto &val : playerArr) {
            QJsonObject pObj = val.toObject();
            Peer p;
            p.id = pObj[QStringLiteral("id")].toInt();
            p.name = pObj[QStringLiteral("name")].toString();
            p.colorHex = pObj[QStringLiteral("color")].toString();
            p.isHost = pObj[QStringLiteral("isHost")].toBool();
            p.isReady = pObj[QStringLiteral("isReady")].toBool();
            m_players.append(p);
        }
        emit playersChanged();
        emit playerCountChanged();
        return;
    }

    // 6. Game Start (Client side)
    if (type == QStringLiteral("game_start")) {
        int levelIndex = json[QStringLiteral("level")].toInt(1);
        m_gameStarted = true;
        emit gameStartedChanged();
        emit gameStartRequested(levelIndex);
        qDebug() << "[NetworkManager] Game start received from host for Level:" << levelIndex;
        return;
    }

    // 7. Player State (Host & Client)
    if (type == QStringLiteral("state")) {
        int id = json[QStringLiteral("id")].toInt();
        if (id == m_localPlayerId) return;

        RemotePlayerState s;
        s.id = id;
        s.name = QStringLiteral("Survivor %1").arg(id);
        s.colorHex = playerColorForId(id);
        s.x = static_cast<float>(json[QStringLiteral("x")].toDouble());
        s.y = static_cast<float>(json[QStringLiteral("y")].toDouble());
        s.z = static_cast<float>(json[QStringLiteral("z")].toDouble());
        s.yaw = static_cast<float>(json[QStringLiteral("yaw")].toDouble());
        s.pitch = static_cast<float>(json[QStringLiteral("pitch")].toDouble());
        s.isMoving = json[QStringLiteral("move")].toBool();
        s.isShooting = json[QStringLiteral("shoot")].toBool();
        s.isCrouching = json[QStringLiteral("crouch")].toBool();
        s.isDead = json[QStringLiteral("dead")].toBool();
        s.isDowned = json[QStringLiteral("down")].toBool();
        s.health = json[QStringLiteral("hp")].toInt(100);
        s.weaponIndex = json[QStringLiteral("wpn")].toInt(0);
        s.lastUpdateMs = QDateTime::currentMSecsSinceEpoch();

        m_remotePlayerStates[id] = s;
        emit remotePlayersChanged();

        // If host, forward to other clients
        if (m_isHost) {
            for (const auto &p : m_players) {
                if (p.id != 1 && p.id != id) {
                    sendJsonTo(json, p.address, p.port);
                }
            }
        }
        return;
    }

    // 8. Shoot Event
    if (type == QStringLiteral("shoot")) {
        int id = json[QStringLiteral("id")].toInt();
        if (id == m_localPlayerId) return;

        QVector3D from(
            static_cast<float>(json[QStringLiteral("fx")].toDouble()),
            static_cast<float>(json[QStringLiteral("fy")].toDouble()),
            static_cast<float>(json[QStringLiteral("fz")].toDouble())
        );
        QVector3D dir(
            static_cast<float>(json[QStringLiteral("dx")].toDouble()),
            static_cast<float>(json[QStringLiteral("dy")].toDouble()),
            static_cast<float>(json[QStringLiteral("dz")].toDouble())
        );
        int weapon = json[QStringLiteral("wpn")].toInt(0);

        emit remotePlayerShotFired(id, from, dir, weapon);

        if (m_isHost) {
            for (const auto &p : m_players) {
                if (p.id != 1 && p.id != id) {
                    sendJsonTo(json, p.address, p.port);
                }
            }
        }
        return;
    }

    // 9. Key Collected
    if (type == QStringLiteral("key")) {
        int keyIdx = json[QStringLiteral("keyIndex")].toInt();
        QString keyName = json[QStringLiteral("keyName")].toString();
        emit remoteKeyCollected(keyIdx, keyName);

        if (m_isHost) {
            sendToAllClients(json);
        }
        return;
    }

    // 10. Door State / Door Toggle
    if (type == QStringLiteral("door") || type == QStringLiteral("door_toggle")) {
        int doorId = json[QStringLiteral("doorId")].toInt();
        bool open = (type == QStringLiteral("door_toggle"))
                  ? json[QStringLiteral("isOpen")].toBool()
                  : json[QStringLiteral("open")].toBool();
        int senderId = json[QStringLiteral("senderId")].toInt(0);
        if (senderId == m_localPlayerId) return;

        emit remoteDoorTriggered(doorId, open);

        if (m_isHost) {
            for (const auto &p : m_players) {
                if (p.id != 1 && p.id != senderId) {
                    sendJsonTo(json, p.address, p.port);
                }
            }
        }
        return;
    }

    // 10b. Pickup Taken
    if (type == QStringLiteral("pickup_taken")) {
        int senderId = json[QStringLiteral("senderId")].toInt(0);
        if (senderId == m_localPlayerId) return;

        QString category = json[QStringLiteral("category")].toString();
        int pickupId = json[QStringLiteral("pickupId")].toInt();
        emit remotePickupTaken(category, pickupId);

        if (m_isHost) {
            for (const auto &p : m_players) {
                if (p.id != 1 && p.id != senderId) {
                    sendJsonTo(json, p.address, p.port);
                }
            }
        }
        return;
    }

    // 11. Enemy Damaged (Client-to-Host hit reporting)
    if (type == QStringLiteral("enemy_hit")) {
        int enemyIndex = json.contains(QStringLiteral("id")) ? json[QStringLiteral("id")].toInt()
                                                             : json[QStringLiteral("enemyIndex")].toInt();
        float damage = static_cast<float>(json[QStringLiteral("damage")].toDouble());
        bool isHeadshot = json[QStringLiteral("isHeadshot")].toBool(false);
        int attackerId = json[QStringLiteral("attackerId")].toInt(0);

        emit remoteEnemyDamaged(enemyIndex, damage);
        emit remoteEnemyHitReceived(enemyIndex, static_cast<int>(damage), isHeadshot, attackerId);
        return;
    }

    // 12. Level Advance
    if (type == QStringLiteral("level_advance")) {
        int nextLevel = json[QStringLiteral("nextLevel")].toInt();
        emit levelAdvanceRequested(nextLevel);

        if (m_isHost) {
            sendToAllClients(json);
        }
        return;
    }

    // 13. Player Left
    if (type == QStringLiteral("leave")) {
        int id = json[QStringLiteral("id")].toInt();
        for (int i = 0; i < m_players.size(); ++i) {
            if (m_players[i].id == id) {
                m_players.removeAt(i);
                break;
            }
        }
        m_remotePlayerStates.remove(id);
        emit playersChanged();
        emit remotePlayersChanged();
        emit playerCountChanged();
        m_statusMessage = QStringLiteral("Survivor %1 disconnected.").arg(id);
        emit statusMessageChanged();
        return;
    }

    // 14. Host-Authoritative Enemy Snapshot (20 Hz)
    if (type == QStringLiteral("enemies_sync")) {
        if (!m_isHost) {
            QJsonArray arr = json[QStringLiteral("enemies")].toArray();
            emit remoteEnemiesSynced(arr);
        }
        return;
    }

    // 15. World Event (Immediate relay: doors, keys, pickups, puzzle targets)
    if (type == QStringLiteral("world_event") || type == QStringLiteral("puzzle_solved")) {
        int senderId = json[QStringLiteral("senderId")].toInt(0);
        if (senderId != 0 && senderId == m_localPlayerId) return;

        QString category = (type == QStringLiteral("puzzle_solved"))
                         ? QStringLiteral("vault")
                         : json[QStringLiteral("category")].toString();
        int entityId = (type == QStringLiteral("puzzle_solved"))
                     ? json[QStringLiteral("puzzleId")].toInt()
                     : json[QStringLiteral("entityId")].toInt();
        int state = (type == QStringLiteral("puzzle_solved"))
                  ? 1
                  : json[QStringLiteral("state")].toInt();
        emit remoteWorldEventReceived(category, entityId, state);

        if (m_isHost) {
            for (const auto &p : m_players) {
                if (p.id != 1 && p.id != senderId) {
                    sendJsonTo(json, p.address, p.port);
                }
            }
        }
        return;
    }

    // 16. Unified World Snapshot (5 Hz Reconciliation from Host)
    if (type == QStringLiteral("world_snapshot")) {
        if (m_isHost) return;
        emit remoteWorldSnapshotReceived(json);
        return;
    }

    // 17. Revive Progress (Hold-[E] 3.0s)
    if (type == QStringLiteral("revive_progress")) {
        int reviverId = json[QStringLiteral("reviverId")].toInt();
        int targetId = json[QStringLiteral("targetId")].toInt();
        float progress = static_cast<float>(json[QStringLiteral("progress")].toDouble());
        emit remoteReviveProgress(reviverId, targetId, progress);
        if (m_isHost) {
            for (const auto &p : m_players) {
                if (p.id != 1 && p.id != reviverId) {
                    sendJsonTo(json, p.address, p.port);
                }
            }
        }
        return;
    }

    // 18. Player Revived
    if (type == QStringLiteral("player_revived")) {
        int targetId = json[QStringLiteral("targetId")].toInt();
        emit remotePlayerRevived(targetId);
        if (m_isHost) {
            sendToAllClients(json);
        }
        return;
    }

    // 19. Mission Failed (TIME_EXPIRED or SQUAD_WIPED)
    if (type == QStringLiteral("mission_failed")) {
        QString reason = json[QStringLiteral("reason")].toString();
        emit remoteMissionFailed(reason);
        return;
    }

    // 20. Floor Complete (Exit elevator extraction advance)
    if (type == QStringLiteral("floor_complete")) {
        int nextLevel = json[QStringLiteral("nextLevel")].toInt();
        emit remoteFloorComplete(nextLevel);
        return;
    }

    // 21. Elevator Squad Status
    if (type == QStringLiteral("elevator_status")) {
        int inCount = json[QStringLiteral("inCount")].toInt();
        int needed = json[QStringLiteral("needed")].toInt();
        emit remoteElevatorStatus(inCount, needed);
        if (m_isHost) {
            sendToAllClients(json);
        }
        return;
    }

    // 22. Enemy Shoot Visuals (Host -> Clients)
    if (type == QStringLiteral("enemy_shoot")) {
        if (!m_isHost) {
            int enemyId = json[QStringLiteral("id")].toInt();
            QVector3D from(
                static_cast<float>(json[QStringLiteral("fx")].toDouble()),
                static_cast<float>(json[QStringLiteral("fy")].toDouble()),
                static_cast<float>(json[QStringLiteral("fz")].toDouble())
            );
            QVector3D targetPos(
                static_cast<float>(json[QStringLiteral("tx")].toDouble()),
                static_cast<float>(json[QStringLiteral("ty")].toDouble()),
                static_cast<float>(json[QStringLiteral("tz")].toDouble())
            );
            bool didHit = json[QStringLiteral("didHit")].toBool();
            emit remoteEnemyShootReceived(enemyId, from, targetPos, didHit);
        }
        return;
    }

    // 23. Authoritative Player Damaged (Host -> Client)
    if (type == QStringLiteral("player_damaged")) {
        int targetId = json[QStringLiteral("targetId")].toInt();
        if (targetId == m_localPlayerId) {
            int damage = json[QStringLiteral("damage")].toInt();
            float sourceX = static_cast<float>(json[QStringLiteral("sourceX")].toDouble());
            float sourceZ = static_cast<float>(json[QStringLiteral("sourceZ")].toDouble());
            qDebug() << "[MP-CLIENT] Received player_damaged targetId:" << targetId << "damage:" << damage;
            emit remotePlayerDamaged(targetId, damage, sourceX, sourceZ);
            emit playerDamaged(targetId, damage, sourceX, sourceZ);
        }
        return;
    }
}

void NetworkManager::sendLocalPlayerState(float x, float y, float z, float yaw, float pitch,
                                          bool isMoving, bool isShooting, bool isCrouching, bool isDead,
                                          int health, int weaponIndex, bool isDowned)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("state");
    json[QStringLiteral("id")] = m_localPlayerId;
    json[QStringLiteral("x")] = x;
    json[QStringLiteral("y")] = y;
    json[QStringLiteral("z")] = z;
    json[QStringLiteral("yaw")] = yaw;
    json[QStringLiteral("pitch")] = pitch;
    json[QStringLiteral("move")] = isMoving;
    json[QStringLiteral("shoot")] = isShooting;
    json[QStringLiteral("crouch")] = isCrouching;
    json[QStringLiteral("dead")] = isDead;
    json[QStringLiteral("down")] = isDowned;
    json[QStringLiteral("hp")] = health;
    json[QStringLiteral("wpn")] = weaponIndex;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendShootEvent(const QVector3D &from, const QVector3D &dir, int weaponIndex)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("shoot");
    json[QStringLiteral("id")] = m_localPlayerId;
    json[QStringLiteral("fx")] = from.x();
    json[QStringLiteral("fy")] = from.y();
    json[QStringLiteral("fz")] = from.z();
    json[QStringLiteral("dx")] = dir.x();
    json[QStringLiteral("dy")] = dir.y();
    json[QStringLiteral("dz")] = dir.z();
    json[QStringLiteral("wpn")] = weaponIndex;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendKeyCollected(int keyIndex, const QString &keyName)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("key");
    json[QStringLiteral("id")] = m_localPlayerId;
    json[QStringLiteral("keyIndex")] = keyIndex;
    json[QStringLiteral("keyName")] = keyName;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendDoorState(int doorId, bool open)
{
    sendDoorToggle(doorId, open);
}

void NetworkManager::sendDoorToggle(int doorId, bool isOpen)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("door_toggle");
    json[QStringLiteral("senderId")] = m_localPlayerId;
    json[QStringLiteral("doorId")] = doorId;
    json[QStringLiteral("isOpen")] = isOpen;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendPickupTaken(const QString &category, int pickupId)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("pickup_taken");
    json[QStringLiteral("senderId")] = m_localPlayerId;
    json[QStringLiteral("category")] = category;
    json[QStringLiteral("pickupId")] = pickupId;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendEnemyHit(int enemyIndex, float damage, bool isHeadshot)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("enemy_hit");
    json[QStringLiteral("id")] = enemyIndex;
    json[QStringLiteral("enemyIndex")] = enemyIndex;
    json[QStringLiteral("damage")] = damage;
    json[QStringLiteral("isHeadshot")] = isHeadshot;
    json[QStringLiteral("attackerId")] = m_localPlayerId;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendLevelAdvance(int nextLevel)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("level_advance");
    json[QStringLiteral("nextLevel")] = nextLevel;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::broadcastEnemiesSync(const QJsonArray &enemies)
{
    if (!m_isMultiplayer || !m_isHost || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("enemies_sync");
    json[QStringLiteral("enemies")] = enemies;

    sendToAllClients(json);
}

void NetworkManager::broadcastEnemyShoot(int enemyId, float fx, float fy, float fz,
                                         float tx, float ty, float tz, bool didHit)
{
    if (!m_isMultiplayer || !m_isHost || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("enemy_shoot");
    json[QStringLiteral("id")] = enemyId;
    json[QStringLiteral("fx")] = fx;
    json[QStringLiteral("fy")] = fy;
    json[QStringLiteral("fz")] = fz;
    json[QStringLiteral("tx")] = tx;
    json[QStringLiteral("ty")] = ty;
    json[QStringLiteral("tz")] = tz;
    json[QStringLiteral("didHit")] = didHit;

    sendToAllClients(json);
}

void NetworkManager::sendPlayerDamaged(int targetId, int damage, float sourceX, float sourceZ)
{
    if (!m_isMultiplayer || !m_isHost || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("player_damaged");
    json[QStringLiteral("targetId")] = targetId;
    json[QStringLiteral("damage")] = damage;
    json[QStringLiteral("sourceX")] = sourceX;
    json[QStringLiteral("sourceZ")] = sourceZ;

    bool sentDirect = false;
    for (const auto &p : m_players) {
        if (!p.isHost && p.id == targetId) {
            sendJsonTo(json, p.address, p.port);
            sentDirect = true;
            break;
        }
    }
    if (!sentDirect) {
        sendToAllClients(json);
    }
}

void NetworkManager::broadcastWorldSnapshot(const QJsonObject &snapshot)
{
    if (!m_isMultiplayer || !m_isHost || !m_gameStarted) return;

    QJsonObject json = snapshot;
    json[QStringLiteral("type")] = QStringLiteral("world_snapshot");

    sendToAllClients(json);
}

void NetworkManager::sendWorldEvent(const QString &category, int entityId, int state)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("world_event");
    json[QStringLiteral("senderId")] = m_localPlayerId;
    json[QStringLiteral("category")] = category;
    json[QStringLiteral("entityId")] = entityId;
    json[QStringLiteral("state")] = state;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendReviveProgress(int targetId, float progress)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("revive_progress");
    json[QStringLiteral("reviverId")] = m_localPlayerId;
    json[QStringLiteral("targetId")] = targetId;
    json[QStringLiteral("progress")] = progress;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendPlayerRevived(int targetId)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("player_revived");
    json[QStringLiteral("targetId")] = targetId;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::broadcastMissionFailed(const QString &reason)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("mission_failed");
    json[QStringLiteral("reason")] = reason;

    if (m_isHost) {
        sendToAllClients(json);
    }
}

void NetworkManager::broadcastFloorComplete(int nextLevel)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("floor_complete");
    json[QStringLiteral("nextLevel")] = nextLevel;

    if (m_isHost) {
        sendToAllClients(json);
    }
}

void NetworkManager::sendElevatorStatus(int inElevatorCount, int neededCount)
{
    if (!m_isMultiplayer || !m_gameStarted) return;

    QJsonObject json;
    json[QStringLiteral("type")] = QStringLiteral("elevator_status");
    json[QStringLiteral("inCount")] = inElevatorCount;
    json[QStringLiteral("needed")] = neededCount;

    if (m_isHost) {
        sendToAllClients(json);
    } else if (!m_hostAddress.isEmpty()) {
        sendJsonTo(json, QHostAddress(m_hostAddress), m_hostPort);
    }
}

void NetworkManager::sendJsonTo(const QJsonObject &json, const QHostAddress &target, quint16 port)
{
    QByteArray data = QJsonDocument(json).toJson(QJsonDocument::Compact);
    m_socket->writeDatagram(data, target, port);
}

void NetworkManager::broadcastJson(const QJsonObject &json, quint16 port)
{
    QByteArray data = QJsonDocument(json).toJson(QJsonDocument::Compact);
    m_broadcastSocket->writeDatagram(data, QHostAddress::Broadcast, port);
    m_broadcastSocket->writeDatagram(data, QHostAddress::LocalHost, port);
}

void NetworkManager::sendToAllClients(const QJsonObject &json)
{
    QByteArray data = QJsonDocument(json).toJson(QJsonDocument::Compact);
    for (const auto &p : m_players) {
        if (!p.isHost) {
            m_socket->writeDatagram(data, p.address, p.port);
        }
    }
}

QVariantList NetworkManager::players() const
{
    QVariantList list;
    for (const auto &p : m_players) {
        QVariantMap m;
        m[QStringLiteral("id")] = p.id;
        m[QStringLiteral("name")] = p.name;
        m[QStringLiteral("color")] = p.colorHex;
        m[QStringLiteral("isHost")] = p.isHost;
        m[QStringLiteral("isReady")] = p.isReady;
        list.append(m);
    }
    return list;
}

QVariantList NetworkManager::remotePlayers() const
{
    QVariantList list;
    for (const auto &s : m_remotePlayerStates) {
        QVariantMap m;
        m[QStringLiteral("id")] = s.id;
        m[QStringLiteral("name")] = s.name;
        m[QStringLiteral("colorHex")] = s.colorHex;
        m[QStringLiteral("x")] = s.x;
        m[QStringLiteral("y")] = s.y;
        m[QStringLiteral("z")] = s.z;
        m[QStringLiteral("yaw")] = s.yaw;
        m[QStringLiteral("pitch")] = s.pitch;
        m[QStringLiteral("isMoving")] = s.isMoving;
        m[QStringLiteral("isShooting")] = s.isShooting;
        m[QStringLiteral("isCrouching")] = s.isCrouching;
        m[QStringLiteral("isDead")] = s.isDead;
        m[QStringLiteral("isDowned")] = s.isDowned;
        m[QStringLiteral("health")] = s.health;
        m[QStringLiteral("weaponIndex")] = s.weaponIndex;
        list.append(m);
    }
    return list;
}

QVariantList NetworkManager::discoveredLobbies() const
{
    QVariantList list;
    for (const auto &l : m_discoveredLobbies) {
        QVariantMap m;
        m[QStringLiteral("code")] = l.code;
        m[QStringLiteral("address")] = l.address.toString();
        m[QStringLiteral("port")] = l.port;
        m[QStringLiteral("name")] = l.name;
        m[QStringLiteral("playerCount")] = l.playerCount;
        m[QStringLiteral("maxPlayers")] = l.maxPlayers;
        list.append(m);
    }
    return list;
}
