import QtQuick
import QtQuick.Controls
import QtQuick3D
import QtMultimedia
import FPSLabGame

Window {
    id: root
    width: 1280
    height: 720
    visible: true
    title: qsTr("FPS Lab Game - Project VANGUARD")
    color: "#090B0E"

    onActiveFocusItemChanged: {
        var shouldLockViewportFocus =
            (gameManager && gameManager.isPlaying &&
             (!puzzleManager || puzzleManager.activePuzzle === 0) &&
             (!levelManager || !levelManager.keypadVisible)) ||
            root.showingPrologue ||
            root.showingLevelBriefing
        if (shouldLockViewportFocus && !inputHandler.activeFocus) {
            inputHandler.forceActiveFocus()
        }
    }

    // ==================== AUDIO MANAGER & SOUND EFFECTS ====================
    AudioManager {
        id: audioManager
    }

    AnimationManager {
        id: animationManager
    }

    function playSound(type) {
        if (!audioManager) return;
        if (type === "gunshot") {
            audioManager.playGunshot()
        } else if (type === "heavy_gunshot") {
            audioManager.playHeavyGunshot()
        } else if (type === "reload") {
            audioManager.playReload()
        } else if (type === "door") {
            audioManager.playDoor()
        } else if (type === "enemy_hit") {
            audioManager.playEnemyHit()
        } else if (type === "death") {
            audioManager.playDeath()
        } else if (type === "enemy_gunshot") {
            audioManager.playEnemyGunshot()
        } else if (type === "pickup") {
            audioManager.playPickup()
        } else if (type === "vent_explode") {
            audioManager.playVentExplosion()
        } else if (type === "level_clear") {
            audioManager.playLevelComplete()
        } else {
            audioManager.playSound(type)
        }
    }

    function playerLookDirection() {
        if (player && typeof player.lookDirection === "function") {
            return player.lookDirection()
        }
        var yawRad = (player.yaw * Math.PI) / 180.0
        var pitchRad = (player.pitch * Math.PI) / 180.0
        return Qt.vector3d(
            Math.sin(yawRad) * Math.cos(pitchRad),
            Math.sin(pitchRad),
            -Math.cos(yawRad) * Math.cos(pitchRad)
        )
    }

    // Cancel all active weapon reload animations and reset viewmodel sub-meshes
    function cancelAllWeaponReloads() {
        if (sniperWeapon) sniperWeapon.cancelReload()
        if (shotgunWeapon) shotgunWeapon.cancelReload()
        if (heavyWeapon) heavyWeapon.cancelReload()

        if (akReloadAnim && akReloadAnim.running) akReloadAnim.stop()
        if (shotgunReloadAnim && shotgunReloadAnim.running) shotgunReloadAnim.stop()

        // Reset AK-47 viewmodel and sub-mesh transforms
        if (weaponHolder) {
            weaponHolder.position = Qt.vector3d(18, -14, -38)
            weaponHolder.eulerRotation = Qt.vector3d(0, 180, 0)
        }
        if (rifleMagazineNode) {
            rifleMagazineNode.position = Qt.vector3d(0, 0, 0)
            rifleMagazineNode.eulerRotation = Qt.vector3d(0, 0, 0)
            rifleMagazineNode.opacity = 1.0
            rifleMagazineNode.visible = true
        }
        if (rifleChargingHandleNode) {
            rifleChargingHandleNode.position = Qt.vector3d(-2.8, 1.2, 2.0)
        }

        // Reset Shotgun viewmodel and sub-mesh transforms
        if (shotgunHolder) {
            shotgunHolder.position = Qt.vector3d(18, -14, -36)
            shotgunHolder.eulerRotation = Qt.vector3d(0, 180, 0)
        }
        if (shotgunBarrelAssembly) {
            shotgunBarrelAssembly.eulerRotation = Qt.vector3d(0, 0, 0)
        }
        if (spentShellNode) spentShellNode.visible = false
        if (freshCartridgeNode) freshCartridgeNode.visible = false
    }

    property bool applyingRemoteWorldUpdate: false

    function applyRemotePickup(category, pickupId) {
        root.applyingRemoteWorldUpdate = true
        if (category === "pickup") {
            var p = root.getPickupById(pickupId)
            if (p && !p.isCollected) {
                p.setCollected(true)
            }
        } else if (category === "ammo") {
            levelManager.markAmmoTileConsumed(pickupId)
        } else if (category === "shotgun") {
            levelManager.setShotgunCollected(true)
        } else if (category === "shotgun_ammo") {
            levelManager.markShotgunAmmoConsumed(pickupId)
        } else if (category === "heavy_weapon") {
            levelManager.setHeavyWeaponCollected(true)
        } else if (category === "key") {
            levelManager.collectKeyRemote(pickupId)
        }
        root.applyingRemoteWorldUpdate = false
    }

    // ==================== LEVEL 1 PUZZLE MANAGER ====================
    PuzzleManager {
        id: puzzleManager
        onPuzzleCompleted: function(puzzleId, name) {
            console.log("[Main] Puzzle completed:", puzzleId, name)
            playSound("pickup")
            if (!root.applyingRemoteWorldUpdate && networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Puzzle solved:", puzzleId, name)
                networkManager.sendWorldEvent("vault", puzzleId, 1)
            }
        }
        onPuzzleFeedback: function(message, colorHex) {
            root.hitNotificationText = message
            root.hitNotificationColor = colorHex
            hitNotificationTimer.restart()
        }
    }

    // ==================== MULTIPLAYER NETWORK MANAGER ====================
    NetworkManager {
        id: networkManager
        onRemotePlayerShotFired: function(peerId, from, dir, wpn) {
            playSound(wpn === 1 ? "heavy_gunshot" : "gunshot")
            animationManager.spawnTracer(from, dir, wpn === 1 ? 1 : 0)
        }
        onRemoteKeyCollected: function(keyIndex, keyName) {
            root.applyingRemoteWorldUpdate = true
            var newlyAdded = levelManager.collectKeyRemote(keyIndex)
            root.applyingRemoteWorldUpdate = false
            if (newlyAdded) {
                root.hitNotificationText = "TEAMMATE RETRIEVED " + keyName
                root.hitNotificationColor = "#2ecc71"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
        }
        onRemoteDoorTriggered: function(doorId, open) {
            console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Applying remote door_toggle doorId=" + doorId + " open=" + open)
            if (levelManager.setDoorOpenRemote(doorId, open)) {
                playSound("door")
            }
        }
        onRemotePickupTaken: function(category, pickupId) {
            console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Applying remote pickup_taken category=" + category + " id=" + pickupId)
            root.applyRemotePickup(category, pickupId)
        }
        onRemoteEnemyHitReceived: function(enemyIndex, damage, isHeadshot, attackerId) {
            if (networkManager.isHost) {
                var e = enemyManager.enemyAt(enemyIndex)
                console.log("[MP-HOST] Received client enemy_hit id=" + enemyIndex + " dmg=" + damage + " attacker=" + attackerId + " alive=" + (e && e.isActive && !e.isDead))
                if (e && e.isActive && !e.isDead) {
                    var attackerPos = player.position
                    var rem = networkManager.remotePlayers
                    for (var i = 0; i < rem.length; ++i) {
                        if (rem[i].id === attackerId) {
                            attackerPos = Qt.vector3d(rem[i].x, rem[i].y, rem[i].z)
                            break
                        }
                    }
                    e.engageTargetFrom(attackerId, attackerPos)
                    e.takeDamage(damage, isHeadshot)
                    root.broadcastEnemiesNow()
                }
            }
        }
        onRemoteEnemyShootReceived: function(enemyId, from, targetPos, didHit) {
            if (!networkManager.isHost) {
                var e = enemyManager.enemyAt(enemyId)
                if (e) e.triggerRemoteMuzzleFlash()
                animationManager.spawnTracer(from, targetPos, 2)
                playSound("enemy_gunshot")
            }
        }
        onPlayerDamaged: function(targetId, damage, sourceX, sourceZ) {
            if (targetId === networkManager.myPlayerId) {
                console.log("[MP-CLIENT] onPlayerDamaged targetId=" + targetId + " dmg=" + damage)
            }
        }
        onRemotePlayerDamaged: function(targetId, damage, sourceX, sourceZ) {
            if (targetId === networkManager.myPlayerId) {
                if (!player.isDead && !root.playerIsDowned && root.playerInvulnerableTimer <= 0) {
                    console.log("[MP-CLIENT] Deducting HP dmg=" + damage + " from P" + targetId)
                    player.takeDamage(damage)
                }
            }
        }
        onLevelAdvanceRequested: function(nextLevel) {
            advanceToNextLevel()
        }
        onRemoteEnemiesSynced: function(enemies) {
            if (!networkManager.isHost) {
                var activeIds = {}
                for (var i = 0; i < enemies.length; ++i) {
                    var item = enemies[i]
                    activeIds[item.id] = true
                    var e = enemyManager.enemyAt(item.id)
                    if (e) {
                        var st = (item.state !== undefined) ? item.state : -1
                        var cs = (item.canShoot !== undefined) ? item.canShoot : false
                        var sh = (item.isShooting !== undefined) ? item.isShooting : false
                        e.syncRemoteExtended(Qt.vector3d(item.x, item.y, item.z), item.yaw, item.hp, item.isDead, st, cs, sh)
                    }
                }
                var total = enemyManager.poolSize()
                for (var k = 0; k < total; ++k) {
                    if (!activeIds[k]) {
                        var poolEnemy = enemyManager.enemyAt(k)
                        if (poolEnemy && poolEnemy.isActive) {
                            poolEnemy.deactivateRemote()
                        }
                    }
                }
            }
        }
        onRemoteWorldEventReceived: function(category, entityId, state) {
            root.applyingRemoteWorldUpdate = true
            if (category === "door") {
                if (levelManager.setDoorOpenRemote(entityId, state === 1)) {
                    playSound("door")
                }
            } else if (category === "pickup" || category === "ammo" || category === "shotgun" || category === "shotgun_ammo" || category === "heavy_weapon" || category === "key") {
                root.applyRemotePickup(category, entityId)
            } else if (category === "target") {
                levelManager.destroyRelayRemote(entityId)
            } else if (category === "vault") {
                if (entityId === 1) puzzleManager.setCraneSolved(true)
                else if (entityId === 2) puzzleManager.setPowerSolved(true)
                else if (entityId === 3) puzzleManager.setSecuritySolved(true)
                else if (entityId === 4) puzzleManager.setCoolantSolved(true)
            } else if (category === "laser_cage") {
                levelManager.setLaserCageActive(state !== 0)
            } else if (category === "override_code") {
                levelManager.setOverrideCodeSolved(state !== 0)
                if (state !== 0) {
                    for (var dIdx = 0; dIdx < levelManager.doorCount(); ++dIdx) {
                        var exitD = levelManager.doorAt(dIdx)
                        if (exitD && exitD.doorType === Door.MainExit) {
                            levelManager.setDoorOpenRemote(dIdx, true)
                        }
                    }
                }
            }
            root.applyingRemoteWorldUpdate = false
        }
        onRemoteWorldSnapshotReceived: function(snapshot) {
            if (networkManager.isHost) return
            root.applyingRemoteWorldUpdate = true
                if (snapshot.openDoors) {
                    var dCount = levelManager.doorCount()
                    for (var d = 0; d < dCount; ++d) {
                        var shouldBeOpen = (snapshot.openDoors.indexOf(d) !== -1)
                        levelManager.reconcileDoorState(d, shouldBeOpen)
                    }
                }
                if (snapshot.collectedPickups) {
                    for (var cp = 0; cp < snapshot.collectedPickups.length; ++cp) {
                        var pItem = root.getPickupById(snapshot.collectedPickups[cp])
                        if (pItem && !pItem.isCollected) pItem.setCollected(true)
                    }
                }
                if (snapshot.consumedAmmoTiles) {
                    for (var ca = 0; ca < snapshot.consumedAmmoTiles.length; ++ca) {
                        levelManager.markAmmoTileConsumed(snapshot.consumedAmmoTiles[ca])
                    }
                }
                if (snapshot.consumedShotgunAmmo) {
                    for (var csa = 0; csa < snapshot.consumedShotgunAmmo.length; ++csa) {
                        levelManager.markShotgunAmmoConsumed(snapshot.consumedShotgunAmmo[csa])
                    }
                }
                if (snapshot.heavyWeaponCollected !== undefined && snapshot.heavyWeaponCollected) {
                    levelManager.setHeavyWeaponCollected(true)
                }
                if (snapshot.shotgunCollected !== undefined && snapshot.shotgunCollected) {
                    levelManager.setShotgunCollected(true)
                }
                if (snapshot.collectedKeys !== undefined) {
                    for (var k = 0; k < 4; ++k) {
                        if ((snapshot.collectedKeys & (1 << k)) && !(levelManager.collectedKeysMask & (1 << k))) {
                            levelManager.collectKeyRemote(k)
                        }
                    }
                }
                if (snapshot.openVaults) {
                    for (var ov = 0; ov < snapshot.openVaults.length; ++ov) {
                        var vId = snapshot.openVaults[ov]
                        if (vId === 1) puzzleManager.setCraneSolved(true)
                        else if (vId === 2) puzzleManager.setPowerSolved(true)
                        else if (vId === 3) puzzleManager.setSecuritySolved(true)
                        else if (vId === 4) puzzleManager.setCoolantSolved(true)
                    }
                }
                var relaysArr = snapshot.destroyedRelays ? snapshot.destroyedRelays : snapshot.destroyedTargets
                if (relaysArr) {
                    var cageAct = (snapshot.laserCageActive !== undefined) ? snapshot.laserCageActive : levelManager.laserCageActive
                    levelManager.reconcileRelays(relaysArr, cageAct)
                } else if (snapshot.laserCageActive !== undefined) {
                    levelManager.setLaserCageActive(snapshot.laserCageActive)
                }
                if (snapshot.overrideCodeSolved !== undefined && snapshot.overrideCodeSolved && !levelManager.overrideCodeSolved) {
                    levelManager.setOverrideCodeSolved(true)
                }
                if (snapshot.missionTimeRemaining !== undefined) {
                    gameManager.setTimeRemaining(snapshot.missionTimeRemaining)
                }
                root.applyingRemoteWorldUpdate = false
        }
        onRemoteReviveProgress: function(reviverId, targetId, progress) {
            if (targetId === networkManager.localPlayerId) {
                root.reviveBeingReceived = true
                root.reviveReceivedProgress = progress
            }
        }
        onRemotePlayerRevived: function(targetId) {
            if (targetId === networkManager.localPlayerId) {
                root.playerIsDowned = false
                root.reviveBeingReceived = false
                player.healthSystem.setHealth(40)
                root.playerInvulnerableTimer = 2.0
                root.hitNotificationText = "REVIVED BY SQUADMATE! (+40 HP)"
                root.hitNotificationColor = "#2ecc71"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
        }
        onRemoteMissionFailed: function(reason) {
            playSound("death")
            root.hitNotificationText = "☠ MISSION FAILED: " + reason
            root.hitNotificationColor = "#e74c3c"
            hitNotificationTimer.restart()
            gameManager.triggerGameOver()
            root.mouseLookActive = false
        }
        onRemoteFloorComplete: function(nextLevel) {
            advanceToNextLevel()
        }
        onRemoteElevatorStatus: function(inCount, neededCount) {
            root.elevatorInCount = inCount
            root.elevatorNeededCount = neededCount
        }
    }

    // ==================== CAMPAIGN & LEVEL MANAGER ====================
    LevelManager {
        id: levelManager
        bossArena: bossArena
        puzzleManager: puzzleManager
        onExitReached: function(nextLevel) {
            if (!networkManager || !networkManager.isMultiplayer) {
                console.log("[Main] Exit tile reached. Advancing to Level:", nextLevel)
                playSound("level_clear")
                advanceToNextLevel()
            }
        }
        onCampaignWon: {
            console.log("[Main] Campaign completed successfully!")
            gameManager.triggerWin()
        }
        onTrapTriggered: function(spawnPos, enemyType) {
            if (!networkManager || !networkManager.isMultiplayer || networkManager.isHost) {
                if (enemyManager.activeCount < enemyManager.maxActive) {
                    if (enemyType === 1) {
                        enemyManager.spawnSentinel(spawnPos)
                    } else {
                        enemyManager.spawnDrone(spawnPos)
                    }
                    root.hitNotificationText = "CROSSFIRE TRAP! AMBUSH SPAWNED BEHIND YOU!"
                    root.hitNotificationColor = "#e74c3c"
                    hitNotificationTimer.restart()
                    playSound("enemy_hit")
                }
            }
        }
        onDoorTriggered: {
            playSound("door")
        }
        onDoorInteractionFeedback: function(message, colorHex) {
            root.hitNotificationText = message
            root.hitNotificationColor = colorHex
            hitNotificationTimer.restart()
        }
        onKeyCollected: function(keyIndex, keyName, collectedCount, totalRequired) {
            root.hitNotificationText = "ACQUIRED " + keyName + " (" + collectedCount + "/" + totalRequired + ")"
            root.hitNotificationColor = "#00e5ff"
            hitNotificationTimer.restart()
            playSound("pickup")
            if (!root.applyingRemoteWorldUpdate && networkManager && networkManager.isMultiplayer) {
                networkManager.sendKeyCollected(keyIndex, keyName)
                networkManager.sendWorldEvent("key", keyIndex, 1)
                networkManager.sendPickupTaken("key", keyIndex)
            }
        }
        onRelayDestroyed: function(index) {
            if (!root.applyingRemoteWorldUpdate && networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Relay destroyed index=" + index)
                networkManager.sendWorldEvent("target", index, 1)
            }
        }
        onOverrideCodeSolvedChanged: {
            if (levelManager.overrideCodeSolved && !root.applyingRemoteWorldUpdate && networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Exit override code solved")
                networkManager.sendWorldEvent("override_code", 1, 1)
            }
        }
        onAmmoTileKeyCollected: function(tileKey) {
            if (!root.applyingRemoteWorldUpdate && networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Ammo tile collected key=" + tileKey)
                networkManager.sendPickupTaken("ammo", tileKey)
            }
        }
    }

    // ==================== CORE GAME ENTITIES ====================
    GameManager {
        id: gameManager
        onDifficultyChanged: root.applyWeaponDifficultyTuning()
        onGameStateChanged: {
            if (!isPlaying) {
                root.mouseLookActive = false
                inputHandler.eKeyHeld = false
                audioManager.stopAmbient()
            } else {
                audioManager.playAmbient(levelManager.currentLevel)
            }
        }
        onTimerWarning: {
            root.hitNotificationText = "⚠️ WARNING: 5 MINUTES REMAINING UNTIL VANGUARD LOCKDOWN!"
            root.hitNotificationColor = "#f39c12"
            hitNotificationTimer.restart()
            playSound("enemy_hit")
        }
        onTimerCritical: {
            root.hitNotificationText = "🚨 CRITICAL ALERT: 60 SECONDS UNTIL FACILITY SELF-DESTRUCT!"
            root.hitNotificationColor = "#ff3333"
            hitNotificationTimer.restart()
            playSound("death")
        }
        onTimeExpired: {
            root.hitNotificationText = "☠ MISSION FAILED: 20-MINUTE TIME LIMIT EXPIRED!"
            root.hitNotificationColor = "#e74c3c"
            hitNotificationTimer.restart()
        }
    }

    GameWorld {
        id: gameWorld
        levelManager: levelManager
    }

    Connections {
        target: gameWorld.door
        function onDoorOpened() { playSound("door") }
        function onDoorClosed() { playSound("door") }
        function onDoorHit() { playSound("door") }
    }

    Player {
        id: player
        world: gameWorld
        onCurrentWeaponIndexChanged: root.cancelAllWeaponReloads()
        onDied: {
            if (networkManager && networkManager.isMultiplayer) {
                var livingCount = 0
                var rem = networkManager.remotePlayers
                for (var i = 0; i < rem.length; ++i) {
                    if (!rem[i].isDead && !rem[i].isDowned) livingCount++
                }
                if (livingCount > 0) {
                    root.playerIsDowned = true
                    root.bleedoutTimer = 30.0
                    player.healthSystem.setHealth(1)
                    inputHandler.syncMovement()
                    root.hitNotificationText = "CRITICAL INJURY — YOU ARE DOWNED! HOLD OUT FOR SQUAD REVIVE"
                    root.hitNotificationColor = "#e67e22"
                    hitNotificationTimer.restart()
                    playSound("enemy_hit")
                    return
                } else if (networkManager.isHost) {
                    networkManager.broadcastMissionFailed("SQUAD_WIPED")
                }
            }
            playSound("death")
            gameManager.triggerGameOver()
            root.mouseLookActive = false
        }
        onDamageTaken: function(amount) {
            animationManager.triggerDamageFlash()
        }
        onHealed: function(amount) {
            animationManager.triggerHealFlash()
        }
    }

    Sniper {
        id: sniperWeapon
        onFired: {
            playSound("gunshot")
            recoilAnim.restart()
            muzzleFlash.visible = true
            flashTimer.restart()
        }
        onReloadingChanged: {
            if (isReloading && isAiming) {
                toggleAim()
            }
        }
        onReloaded: playSound("reload")
        onShotFired: function(hitPoint, hitType) {
            animationManager.spawnTracer(player.cameraPosition, hitPoint, 0)
            if (networkManager && networkManager.isMultiplayer) {
                networkManager.sendShootEvent(player.cameraPosition, hitPoint, 0)
            }
            if (hitType === Sniper.EnemyHead || hitType === Sniper.EnemyBody) {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 1)
            } else if (hitType === Sniper.CoolingVent) {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 2)
            } else {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 0)
            }
        }
        onTargetHit: function(hitPoint, hitType) {
            playSound("enemy_hit")
            if (hitType === Sniper.EnemyHead) {
                root.hitNotificationText = "HEADSHOT! CRITICAL HIT"
                root.hitNotificationColor = "#e74c3c"
            } else {
                root.hitNotificationText = "BODY HIT (+40 DMG)"
                root.hitNotificationColor = "#f39c12"
            }
            hitNotificationTimer.restart()
        }
        onEnemyHit: function(enemy, isHeadshot, damage) {
            if (!enemy) return
            if (networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Weapon hit enemy id=" + enemyManager.indexOfEnemy(enemy) + " dmg=" + damage + " hpNow=" + enemy.health)
            }
            var typeStr = (enemy.enemyType === Enemy.Drone) ? "DRONE" : "SENTINEL"
            var isClientOnly = (networkManager && networkManager.isMultiplayer && !networkManager.isHost)
            if (enemy.isDead) {
                var score = enemy.scoreValue
                gameManager.addScore(score)
                if (levelManager.currentLevel === 3) {
                    root.hitNotificationText = "DRONE ELIMINATED (+" + score + " PTS) [0/" + enemy.maxHealth + " HP] — TARGET THE 4 VENTS!"
                } else {
                    root.hitNotificationText = typeStr + " ELIMINATED (+" + score + " PTS) [0/" + enemy.maxHealth + " HP]"
                }
                root.hitNotificationColor = "#2ecc71"
            } else {
                var shownHp = isClientOnly ? Math.max(0, enemy.health - damage) : enemy.health
                var hitLabel = isHeadshot ? "HEADSHOT!" : "BODY HIT"
                root.hitNotificationText = typeStr + " " + hitLabel + " (-" + damage + " HP) [" + shownHp + "/" + enemy.maxHealth + " HP]"
                root.hitNotificationColor = isHeadshot ? "#e74c3c" : "#f39c12"
            }
            hitNotificationTimer.restart()
        }
        onVentHit: function(vent, damage) {
            playSound("enemy_hit")
            root.hitNotificationText = "COOLING VENT #" + (vent.ventIndex + 1) + " HIT (-" + damage + " HP) [" + vent.health + "/" + vent.maxHealth + " HP]"
            root.hitNotificationColor = "#00e5ff"
            hitNotificationTimer.restart()
        }
    }

    HeavyWeapon {
        id: heavyWeapon
        onFired: {
            playSound("heavy_gunshot")
            heavyRecoilAnim.restart()
            heavyMuzzleFlash.visible = true
            heavyFlashTimer.restart()
        }
        onReloaded: playSound("reload")
        onShotFired: function(hitPoint, hitType) {
            animationManager.spawnTracer(player.cameraPosition, hitPoint, 1)
            if (networkManager && networkManager.isMultiplayer) {
                networkManager.sendShootEvent(player.cameraPosition, hitPoint, 1)
            }
            if (hitType === HeavyWeapon.EnemyHead || hitType === HeavyWeapon.EnemyBody) {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 1)
            } else if (hitType === HeavyWeapon.CoolingVent) {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 2)
            } else {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 0)
            }
        }
        onTargetHit: function(hitPoint, hitType) {
            playSound("enemy_hit")
            if (hitType === HeavyWeapon.EnemyHead) {
                root.hitNotificationText = "PLASMA HEADSHOT! (+50 DMG)"
                root.hitNotificationColor = "#00e5ff"
            } else {
                root.hitNotificationText = "PLASMA HIT (+25 DMG)"
                root.hitNotificationColor = "#3498db"
            }
            hitNotificationTimer.restart()
        }
        onEnemyHit: function(enemy, isHeadshot, damage) {
            if (!enemy) return
            if (networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Weapon hit enemy id=" + enemyManager.indexOfEnemy(enemy) + " dmg=" + damage + " hpNow=" + enemy.health)
            }
            var typeStr = (enemy.enemyType === Enemy.Drone) ? "DRONE" : "SENTINEL"
            var isClientOnly = (networkManager && networkManager.isMultiplayer && !networkManager.isHost)
            if (enemy.isDead) {
                var score = enemy.scoreValue
                gameManager.addScore(score)
                if (levelManager.currentLevel === 3) {
                    root.hitNotificationText = "DRONE ELIMINATED (+" + score + " PTS) [0/" + enemy.maxHealth + " HP] — TARGET THE 4 VENTS!"
                } else {
                    root.hitNotificationText = typeStr + " ELIMINATED (+" + score + " PTS) [0/" + enemy.maxHealth + " HP]"
                }
                root.hitNotificationColor = "#2ecc71"
            } else {
                var shownHp = isClientOnly ? Math.max(0, enemy.health - damage) : enemy.health
                var hitLabel = isHeadshot ? "PLASMA HEADSHOT!" : "PLASMA HIT"
                root.hitNotificationText = typeStr + " " + hitLabel + " (-" + damage + " HP) [" + shownHp + "/" + enemy.maxHealth + " HP]"
                root.hitNotificationColor = "#00e5ff"
            }
            hitNotificationTimer.restart()
        }
        onVentHit: function(vent, damage) {
            playSound("enemy_hit")
            root.hitNotificationText = "PLASMA VENT #" + (vent.ventIndex + 1) + " HIT (-" + damage + " HP) [" + vent.health + "/" + vent.maxHealth + " HP]"
            root.hitNotificationColor = "#00e5ff"
            hitNotificationTimer.restart()
        }
    }

    Shotgun {
        id: shotgunWeapon
        onFired: {
            playSound("gunshot")
            shotgunRecoilAnim.restart()
            shotgunMuzzleFlash.visible = true
            shotgunFlashTimer.restart()
        }
        onReloadingChanged: {
            if (isReloading && isAiming) {
                toggleAim()
            }
        }
        onReloaded: playSound("reload")
        onShotFired: function(hitPoint, hitType) {
            animationManager.spawnTracer(player.cameraPosition, hitPoint, 0)
            if (networkManager && networkManager.isMultiplayer) {
                networkManager.sendShootEvent(player.cameraPosition, hitPoint, 2)
            }
            if (hitType === Shotgun.EnemyHead || hitType === Shotgun.EnemyBody) {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 1)
            } else if (hitType === Shotgun.CoolingVent) {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 2)
            } else {
                animationManager.spawnSparks(hitPoint, Qt.vector3d(0, 1, 0), 0)
            }
        }
        onTargetHit: function(hitPoint, hitType) {
            playSound("enemy_hit")
            root.hitNotificationText = "DEVASTATING BLAST! (+220 DMG)"
            root.hitNotificationColor = "#ff5722"
            hitNotificationTimer.restart()
        }
        onEnemyHit: function(enemy, isHeadshot, damage) {
            if (!enemy) return
            if (networkManager && networkManager.isMultiplayer) {
                console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Weapon hit enemy id=" + enemyManager.indexOfEnemy(enemy) + " dmg=" + damage + " hpNow=" + enemy.health)
            }
            var typeStr = (enemy.enemyType === Enemy.Drone) ? "DRONE" : "SENTINEL"
            var isClientOnly = (networkManager && networkManager.isMultiplayer && !networkManager.isHost)
            if (enemy.isDead) {
                var score = enemy.scoreValue
                gameManager.addScore(score)
                root.hitNotificationText = typeStr + " OBLITERATED! (+" + score + " PTS)"
                root.hitNotificationColor = "#2ecc71"
            } else {
                var shownHp = isClientOnly ? Math.max(0, enemy.health - damage) : enemy.health
                root.hitNotificationText = typeStr + " BLASTED (-" + damage + " HP) [" + shownHp + "/" + enemy.maxHealth + " HP]"
                root.hitNotificationColor = "#ff5722"
            }
            hitNotificationTimer.restart()
        }
        onVentHit: function(vent, damage) {
            playSound("enemy_hit")
            root.hitNotificationText = "HEAVY BLAST VENT #" + (vent.ventIndex + 1) + " HIT (-" + damage + " HP)"
            root.hitNotificationColor = "#ff5722"
            hitNotificationTimer.restart()
        }
    }

    readonly property var activeWeapon: (player.currentWeaponIndex === 0) ? sniperWeapon : ((player.currentWeaponIndex === 1) ? heavyWeapon : shotgunWeapon)

    // ==================== BOSS ARENA & COOLING VENTS (Stage V7) ====================
    BossArena {
        id: bossArena
        onBossDefeated: {
            console.log("[Main] All 4 Cooling Vents destroyed! VANGUARD core overloaded — awaiting physical extraction.")
            enemyManager.clearAll()
            gameManager.addScore(1000)
            root.hitNotificationText = "CORE OVERLOADED — UNLOCK & REACH EXTRACTION!"
            root.hitNotificationColor = "#2ecc71"
            hitNotificationTimer.restart()
            playSound("vent_explode")
        }
        onVentDestroyed: function(index) {
            gameManager.addScore(250)
            root.hitNotificationText = "COOLING VENT " + (index + 1) + " DESTROYED! (" + (4 - bossArena.activeVentsCount) + "/4) [+250 PTS]"
            root.hitNotificationColor = "#e74c3c"
            hitNotificationTimer.restart()
            playSound("vent_explode")
            var ventObj = bossArena.ventAt(index)
            if (ventObj) {
                animationManager.spawnVentBurst(ventObj.position)
            }
        }
    }

    // ==================== ENEMY MANAGER (Stage V4) ====================
    EnemyManager {
        id: enemyManager
        isAuthoritative: !networkManager || !networkManager.isMultiplayer || networkManager.isHost
        onEnemyShotFired: {
            playSound("enemy_gunshot")
        }
        onEnemyBulletFired: function(from, targetPos, didHit) {
            animationManager.spawnTracer(from, targetPos, 2)
        }
        onEnemyBulletFiredWithId: function(enemyId, from, targetPos, didHit) {
            if (networkManager && networkManager.isMultiplayer && networkManager.isHost) {
                networkManager.broadcastEnemyShoot(enemyId, from.x, from.y, from.z, targetPos.x, targetPos.y, targetPos.z, didHit)
            }
        }
        onRemotePlayerAttacked: function(targetPlayerId, damage, sourceX, sourceZ) {
            if (networkManager && networkManager.isMultiplayer && networkManager.isHost) {
                console.log("[MP-HOST] Sending player_damaged to P" + targetPlayerId + " dmg=" + damage)
                networkManager.sendPlayerDamaged(targetPlayerId, damage, sourceX, sourceZ)
            }
        }
        onClientEnemyHit: function(index, damage, isHeadshot) {
            if (networkManager && networkManager.isMultiplayer && !networkManager.isHost) {
                console.log("[MP-CLIENT] Sending enemy_hit id=" + index + " dmg=" + damage + " hs=" + isHeadshot)
                networkManager.sendEnemyHit(index, damage, isHeadshot)
            }
        }
        onEnemyDamaged: function(index, damage, isHeadshot) {
            if (networkManager && networkManager.isMultiplayer) {
                if (networkManager.isHost) {
                    console.log("[MP-HOST] Authoritative enemy damaged id=" + index + " dmg=" + damage + " -> broadcasting")
                    root.broadcastEnemiesNow()
                } else {
                    networkManager.sendEnemyHit(index, damage, isHeadshot)
                }
            }
        }
        Component.onCompleted: {
            setWorld(gameWorld)
            setNetworkManager(networkManager)
        }
    }

    // ==================== LEVEL 1 VOXEL PICKUPS ====================
    Pickup {
        id: pickupFood
        position: Qt.vector3d(250, 25, 2650) // Row 26, Col 2 (South alcove)
        itemType: Inventory.FoodPack
    }

    Pickup {
        id: pickupBandage
        position: Qt.vector3d(550, 25, 2350) // Row 23, Col 5 (Southwest loop)
        itemType: Inventory.Bandage
    }

    Pickup {
        id: pickupMedkit
        position: Qt.vector3d(750, 25, 1750) // Row 17, Col 7 (West storage room)
        itemType: Inventory.Medkit
    }

    Pickup {
        id: pickupExtraBandage
        position: Qt.vector3d(2550, 25, 1050) // Row 10, Col 25 (Inside Loading Bay)
        itemType: Inventory.Bandage
    }

    Pickup {
        id: pickupExtraFood
        position: Qt.vector3d(2550, 25, 350) // Row 3, Col 25 (Before Elevator)
        itemType: Inventory.FoodPack
    }

    Pickup {
        id: pickupExtraMedkit
        position: Qt.vector3d(1450, 25, 2550) // Row 25, Col 14 (South corridor alcove)
        itemType: Inventory.Medkit
    }

    // Spawn Room Pickups (Rows 41..43, Cols 22..24)
    Pickup { id: pickupSpawnMedkit1; itemType: Inventory.Medkit; position: Qt.vector3d(2250, 25, 4250) }
    Pickup { id: pickupSpawnMedkit2; itemType: Inventory.Medkit; position: Qt.vector3d(2450, 25, 4250) }
    Pickup { id: pickupSpawnFood1; itemType: Inventory.FoodPack; position: Qt.vector3d(2250, 25, 4150) }
    Pickup { id: pickupSpawnFood2; itemType: Inventory.FoodPack; position: Qt.vector3d(2450, 25, 4150) }
    Pickup { id: pickupSpawnBandage1; itemType: Inventory.Bandage; position: Qt.vector3d(2250, 25, 4350) }
    Pickup { id: pickupSpawnBandage2; itemType: Inventory.Bandage; position: Qt.vector3d(2450, 25, 4350) }

    // Level 1 Room Pickups
    Pickup { id: pickupL1KitingMedkit; itemType: Inventory.Medkit; position: Qt.vector3d(650, 25, 3450) }
    Pickup { id: pickupL1SpineBandage; itemType: Inventory.Bandage; position: Qt.vector3d(2450, 25, 3050) }
    Pickup { id: pickupL1GalleryFood; itemType: Inventory.FoodPack; position: Qt.vector3d(4150, 25, 3450) }
    Pickup { id: pickupL1GalleryBandage; itemType: Inventory.Bandage; position: Qt.vector3d(3450, 25, 3450) }
    Pickup { id: pickupL1PatrolMedkit; itemType: Inventory.Medkit; position: Qt.vector3d(650, 25, 750) }
    Pickup { id: pickupL1PatrolFood; itemType: Inventory.FoodPack; position: Qt.vector3d(1350, 25, 1550) }
    Pickup { id: pickupL1VaultMedkit; itemType: Inventory.Medkit; position: Qt.vector3d(4350, 25, 750) }
    Pickup { id: pickupL1VaultBandage; itemType: Inventory.Bandage; position: Qt.vector3d(3450, 25, 1550) }
    Pickup { id: pickupL1StorageMedkit; itemType: Inventory.Medkit; position: Qt.vector3d(2750, 25, 750) }
    Pickup { id: pickupL1StorageFood; itemType: Inventory.FoodPack; position: Qt.vector3d(1950, 25, 750) }

    property var l1ExtraPickups: [
        pickupSpawnMedkit1, pickupSpawnMedkit2,
        pickupSpawnFood1, pickupSpawnFood2,
        pickupSpawnBandage1, pickupSpawnBandage2,
        pickupL1KitingMedkit, pickupL1SpineBandage,
        pickupL1GalleryFood, pickupL1GalleryBandage,
        pickupL1PatrolMedkit, pickupL1PatrolFood,
        pickupL1VaultMedkit, pickupL1VaultBandage,
        pickupL1StorageMedkit, pickupL1StorageFood
    ]

    // Level 3 Spawn Room Pickups (Row 34..37, Col 18..22)
    Pickup { id: pickupL3SpawnMedkit1; itemType: Inventory.Medkit; position: Qt.vector3d(1850, 25, 3650) }
    Pickup { id: pickupL3SpawnMedkit2; itemType: Inventory.Medkit; position: Qt.vector3d(2250, 25, 3650) }
    Pickup { id: pickupL3SpawnMedkit3; itemType: Inventory.Medkit; position: Qt.vector3d(2050, 25, 3450) }
    Pickup { id: pickupL3SpawnBandage1; itemType: Inventory.Bandage; position: Qt.vector3d(1850, 25, 3550) }
    Pickup { id: pickupL3SpawnBandage2; itemType: Inventory.Bandage; position: Qt.vector3d(2250, 25, 3550) }
    Pickup { id: pickupL3SpawnBandage3; itemType: Inventory.Bandage; position: Qt.vector3d(1950, 25, 3450) }
    Pickup { id: pickupL3SpawnBandage4; itemType: Inventory.Bandage; position: Qt.vector3d(2150, 25, 3450) }
    Pickup { id: pickupL3SpawnFood1; itemType: Inventory.FoodPack; position: Qt.vector3d(1850, 25, 3750) }
    Pickup { id: pickupL3SpawnFood2; itemType: Inventory.FoodPack; position: Qt.vector3d(2250, 25, 3750) }

    property var l3SpawnPickups: [
        pickupL3SpawnMedkit1, pickupL3SpawnMedkit2, pickupL3SpawnMedkit3,
        pickupL3SpawnBandage1, pickupL3SpawnBandage2, pickupL3SpawnBandage3, pickupL3SpawnBandage4,
        pickupL3SpawnFood1, pickupL3SpawnFood2
    ]

    // ==================== LEVEL FLOW & STATS PERSISTENCE ====================
    function applyWeaponDifficultyTuning() {
        if (levelManager.currentLevel === 3) {
            if (gameManager.difficultyName === "EASY") {
                sniperWeapon.setMaxAmmo(10)
                sniperWeapon.setAmmo(10)
                sniperWeapon.addReserveAmmo(20)
            } else {
                sniperWeapon.setMaxAmmo(5)
                sniperWeapon.setAmmo(5)
            }
        } else {
            sniperWeapon.setMaxAmmo(5)
        }
    }

    function setupLevel(lvl, isTransition) {
        console.log("[Main] setupLevel called for level:", lvl, "Difficulty:", gameManager.difficultyName, "isTransition:", isTransition)

        // Save persistent player stats across level transitions
        var savedHealth = 100
        var savedHasHeavy = false
        var savedHasShotgun = false
        var savedCurrentWeapon = 0
        var savedSniperAmmo = 5
        var savedSniperReserve = 20
        var savedHeavyAmmo = 30
        var savedHeavyReserve = 90
        var savedShotgunAmmo = 1
        var savedShotgunReserve = 6
        var savedFood = 0
        var savedBandages = 0
        var savedMedkits = 0

        if (isTransition) {
            gameManager.saveLevelEntryTime()
            savedHealth = (player.healthSystem) ? player.healthSystem.health : player.health
            savedHasHeavy = player.hasHeavyWeapon
            savedHasShotgun = player.hasShotgun
            savedCurrentWeapon = player.currentWeaponIndex
            savedSniperAmmo = sniperWeapon.ammo
            savedSniperReserve = sniperWeapon.reserveAmmo
            savedHeavyAmmo = heavyWeapon.ammo
            savedHeavyReserve = heavyWeapon.reserveAmmo
            savedShotgunAmmo = shotgunWeapon.ammo
            savedShotgunReserve = shotgunWeapon.reserveAmmo
            if (player.inventory) {
                savedFood = player.inventory.foodPacks
                savedBandages = player.inventory.bandages
                savedMedkits = player.inventory.medkits
            }
        }

        bossArena.reset()
        levelManager.loadLevel(lvl, true)
        animationManager.clearAll()
        root.cancelAllWeaponReloads()
        player.reset()
        player.position = levelManager.spawnPosition
        player.setPosition(levelManager.spawnPosition)
        player.setRotation(0.0, 0.0)
        enemyManager.clearAll()
        gameWorld.resetWorld()

        if (isTransition) {
            // Restore persistent player stats
            if (player.healthSystem) {
                player.healthSystem.health = Math.max(1, savedHealth)
            }
            player.hasHeavyWeapon = savedHasHeavy
            player.setHasHeavyWeapon(savedHasHeavy)
            player.hasShotgun = savedHasShotgun
            player.setHasShotgun(savedHasShotgun)
            player.currentWeaponIndex = savedCurrentWeapon
            player.setCurrentWeaponIndex(savedCurrentWeapon)
            if (player.inventory) {
                if (savedFood > 0) player.inventory.addItem(0, savedFood)
                if (savedBandages > 0) player.inventory.addItem(1, savedBandages)
                if (savedMedkits > 0) player.inventory.addItem(2, savedMedkits)
            }
            sniperWeapon.setAmmo(savedSniperAmmo)
            sniperWeapon.setReserveAmmo(savedSniperReserve)
            if (savedHasHeavy) {
                heavyWeapon.setAmmo(savedHeavyAmmo)
                heavyWeapon.setReserveAmmo(savedHeavyReserve)
            }
            if (savedHasShotgun) {
                shotgunWeapon.setAmmo(savedShotgunAmmo)
                shotgunWeapon.setReserveAmmo(savedShotgunReserve)
            }
        } else {
            // Fresh start / Restart: Weapon ammo & difficulty tuning
            if (lvl === 3) {
                if (gameManager.difficultyName === "EASY") {
                    sniperWeapon.setMaxAmmo(10)
                    sniperWeapon.setAmmo(10)
                    sniperWeapon.resetAmmo()
                    sniperWeapon.addReserveAmmo(20)
                } else {
                    sniperWeapon.setMaxAmmo(5)
                    sniperWeapon.setAmmo(5)
                    sniperWeapon.resetAmmo()
                }
                player.hasHeavyWeapon = true
                player.setHasHeavyWeapon(true)
                heavyWeapon.resetAmmo()
            } else {
                sniperWeapon.setMaxAmmo(5)
                sniperWeapon.setAmmo(5)
                sniperWeapon.resetAmmo()
                player.hasHeavyWeapon = false
                player.setHasHeavyWeapon(false)
            }
            player.hasShotgun = false
            player.setHasShotgun(false)
            shotgunWeapon.resetAmmo()
        }

        // Medical Pickups placement for all 3 levels
        if (lvl === 1) {
            // Spawn Room Pickups (Rows 41..43, Cols 22..24)
            pickupSpawnMedkit1.position = Qt.vector3d(2250, 25, 4250)
            pickupSpawnMedkit2.position = Qt.vector3d(2450, 25, 4250)
            pickupSpawnFood1.position = Qt.vector3d(2250, 25, 4150)
            pickupSpawnFood2.position = Qt.vector3d(2450, 25, 4150)
            pickupSpawnBandage1.position = Qt.vector3d(2250, 25, 4350)
            pickupSpawnBandage2.position = Qt.vector3d(2450, 25, 4350)

            // Room Pickups throughout Level 1
            pickupFood.position = Qt.vector3d(650, 25, 2750)       // Key 1 Kiting Bay
            pickupBandage.position = Qt.vector3d(1350, 25, 3450)   // Key 1 Kiting Bay
            pickupL1KitingMedkit.position = Qt.vector3d(650, 25, 3450)
            pickupL1SpineBandage.position = Qt.vector3d(2450, 25, 3050) // Central Spine
            pickupExtraFood.position = Qt.vector3d(2250, 25, 2050)      // Central Spine
            pickupMedkit.position = Qt.vector3d(3450, 25, 2850)        // Key 2 Shooting Gallery
            pickupL1GalleryFood.position = Qt.vector3d(4150, 25, 3450)
            pickupL1GalleryBandage.position = Qt.vector3d(3450, 25, 3450)
            pickupL1PatrolMedkit.position = Qt.vector3d(650, 25, 750)  // Key 3 Sentinel Patrol
            pickupL1PatrolFood.position = Qt.vector3d(1350, 25, 1550)
            pickupL1VaultMedkit.position = Qt.vector3d(4350, 25, 750)    // Key 4 Mixed Vault
            pickupL1VaultBandage.position = Qt.vector3d(3450, 25, 1550)
            pickupL1StorageMedkit.position = Qt.vector3d(2750, 25, 750)  // Storage Room
            pickupL1StorageFood.position = Qt.vector3d(1950, 25, 750)
            pickupExtraMedkit.position = Qt.vector3d(2350, 25, 1050)
            pickupExtraBandage.position = Qt.vector3d(2550, 25, 1250)

            for (var spi = 0; spi < l1ExtraPickups.length; ++spi) {
                l1ExtraPickups[spi].reset()
            }
        } else if (lvl === 2) {
            for (var spi2 = 0; spi2 < l1ExtraPickups.length; ++spi2) {
                l1ExtraPickups[spi2].isCollected = true
            }
            pickupBandage.position = Qt.vector3d(450, 25, 6150)
            pickupMedkit.position = Qt.vector3d(950, 25, 6150)
            pickupExtraBandage.position = Qt.vector3d(450, 25, 3850)
            pickupExtraMedkit.position = Qt.vector3d(2650, 25, 2850)
            pickupFood.position = Qt.vector3d(3250, 25, 3450)
            pickupExtraFood.position = Qt.vector3d(4450, 25, 5550)
        } else if (lvl === 3) {
            for (var spi3 = 0; spi3 < l1ExtraPickups.length; ++spi3) {
                l1ExtraPickups[spi3].isCollected = true
            }
            for (var l3pi = 0; l3pi < l3SpawnPickups.length; ++l3pi) {
                l3SpawnPickups[l3pi].isCollected = false
                l3SpawnPickups[l3pi].reset()
            }
            pickupBandage.position = Qt.vector3d(1850, 25, 3450)
            pickupMedkit.position = Qt.vector3d(2250, 25, 3450)
            pickupFood.position = Qt.vector3d(2050, 25, 3650)
            pickupExtraBandage.position = Qt.vector3d(450, 25, 2050)
            pickupExtraMedkit.position = Qt.vector3d(3650, 25, 2050)
            pickupExtraFood.position = Qt.vector3d(2050, 25, 450)
        }
        if (lvl !== 3) {
            for (var l3c = 0; l3c < l3SpawnPickups.length; ++l3c) {
                l3SpawnPickups[l3c].isCollected = true
            }
        }
        pickupFood.reset()
        pickupBandage.reset()
        pickupMedkit.reset()
        pickupExtraBandage.reset()
        pickupExtraFood.reset()
        pickupExtraMedkit.reset()

        root.mouseLookActive = false
        root.hitNotificationText = "LEVEL " + lvl + ": " + levelManager.currentLevelName
        root.hitNotificationColor = (lvl === 3) ? "#00e5ff" : "#2ecc71"
        hitNotificationTimer.restart()

        inputHandler.moveForward = false
        inputHandler.moveBackward = false
        inputHandler.moveLeft = false
        inputHandler.moveRight = false
        inputHandler.syncMovement()

        if (gameManager.isPlaying) {
            audioManager.playAmbient(lvl)
        } else {
            audioManager.stopAmbient()
        }
        if (lvl === 1) {
            puzzleManager.resetAllPuzzles()
        } else {
            puzzleManager.closeActivePuzzle()
        }
        root.enemySpawnCountdown = 2.0
        root.enemiesSpawnedForLevel = false

        if (lvl >= 1 && lvl <= 3) {
            root.showingLevelBriefing = true
            levelBriefingOverlay.startForLevel(lvl)
        } else {
            root.showingLevelBriefing = false
        }
    }

    function startNewCampaign(startLvl) {
        var targetLvl = (startLvl && startLvl > 0) ? startLvl : 1
        levelManager.resetAllCampaignKeys()
        puzzleManager.resetAllPuzzles()
        setupLevel(targetLvl, false)
        gameManager.startGame()
    }

    function restartCurrentLevel() {
        var lvl = (levelManager.currentLevel >= 1 && levelManager.currentLevel <= 3)
            ? levelManager.currentLevel : 1
        levelManager.resetMissionKeys(lvl)
        levelManager.resetGasEmergency()
        if (lvl === 1) {
            puzzleManager.resetAllPuzzles()
        }
        setupLevel(lvl, false)
        gameManager.restartCurrentLevel()
        if (root.showingLevelBriefing) {
            root.mouseLookActive = false
            levelBriefingOverlay.forceActiveFocus()
        } else {
            audioManager.playAmbient(lvl)
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
    }

    function startCampaign() {
        var startLvl = (mainMenu.selectedLevel > 0) ? mainMenu.selectedLevel : 1
        startNewCampaign(startLvl)
    }

    function spawnEnemiesForLevel() {
        var currentLvl = levelManager.currentLevel
        if (currentLvl === 1) {
            // Level 1: Dynamic enemy population (8-14 weighted Shock Drones, Ranged Drones, Sentinels)
            levelManager.spawnLevel1DynamicEnemies(enemyManager)
            console.log("[Main] Level 1 Dynamic Enemies spawned. Active:", enemyManager.activeCount)
        } else if (currentLvl === 2) {
            // Level 2: Spawn Sentinels at hallways & vaults
            var sCount = levelManager.sentinelSpawnCount()
            for (var s = 0; s < sCount; ++s) {
                enemyManager.spawnSentinel(levelManager.sentinelSpawn(s))
            }
            // Level 2: Spawn patrol Drones across corridors
            var dCount = levelManager.droneSpawnCount()
            for (var d = 0; d < dCount; ++d) {
                enemyManager.spawnDrone(levelManager.droneSpawn(d))
            }
            console.log("[Main] Level 2 Enemies spawned - Sentinels:", sCount, "Drones:", dCount, "Active:", enemyManager.activeCount)
        } else if (currentLvl === 3) {
            // Level 3: Final server room (Logic Core arena) guards:
            // 2 Sentinels and 6 Drones stationed in the final server room
            var s3Count = levelManager.sentinelSpawnCount()
            for (var s3 = 0; s3 < s3Count; ++s3) {
                enemyManager.spawnSentinel(levelManager.sentinelSpawn(s3))
            }
            var d3Count = levelManager.droneSpawnCount()
            for (var d3 = 0; d3 < d3Count; ++d3) {
                enemyManager.spawnDrone(levelManager.droneSpawn(d3))
            }
            console.log("[Main] Level 3 Final Server Room initialized - Sentinels:", s3Count, "Drones:", d3Count, "Active:", enemyManager.activeCount)
        } else {
            // Test level fallback
            var blockSize = levelManager.blockSize
            var droneX = (8 + 0.5) * blockSize
            var droneZ = (5 + 0.5) * blockSize
            enemyManager.spawnDrone(Qt.vector3d(droneX, 0, droneZ))

            var sentinelX = (7 + 0.5) * blockSize
            var sentinelZ = (7 + 0.5) * blockSize
            enemyManager.spawnSentinel(Qt.vector3d(sentinelX, 0, sentinelZ))
            console.log("[Main] Test enemies spawned. Active:", enemyManager.activeCount)
        }
    }

    function advanceToNextLevel() {
        if (networkManager && networkManager.isMultiplayer) {
            if (player.isDead || root.playerIsDowned) {
                root.playerIsDowned = false
                player.healthSystem.setHealth(75)
            }
        }
        var nextLvl = levelManager.currentLevel + 1
        if (nextLvl > 3) {
            levelManager.loadLevel(4)
            gameManager.showStory()
            return
        }
        setupLevel(nextLvl, true)
        gameManager.showStory()
    }

    // ==================== CO-OP MULTIPLAYER SYNC & REVIVE STATE ====================
    property bool playerIsDowned: false
    property real bleedoutTimer: 30.0
    property real reviveProgress: 0.0
    property real playerInvulnerableTimer: 0.0
    property int nearbyDownedTeammateId: 0
    property bool reviveBeingReceived: false
    property real reviveReceivedProgress: 0.0
    property int elevatorInCount: 0
    property int elevatorNeededCount: 1
    property real elevatorCountdown: 0.0
    property bool elevatorExtracting: false
    property string elevatorPromptText: ""
    property vector3d spectatorCameraPos: Qt.vector3d(0, 75, 0)
    property vector3d spectatorCameraRot: Qt.vector3d(0, 0, 0)

    function allPickupsList() {
        return [
            pickupFood, pickupBandage, pickupMedkit,
            pickupExtraBandage, pickupExtraFood, pickupExtraMedkit
        ].concat(l1ExtraPickups || []).concat(l3SpawnPickups || [])
    }
    function getPickupById(id) {
        var list = allPickupsList()
        return (id >= 0 && id < list.length) ? list[id] : null
    }

    function broadcastEnemiesNow() {
        if (!networkManager || !networkManager.isMultiplayer || !networkManager.isHost || !gameManager.isPlaying) return
        var list = []
        var count = enemyManager.poolSize()
        for (var i = 0; i < count; ++i) {
            var e = enemyManager.enemyAt(i)
            if (e && e.isActive) {
                list.push({
                    "id": i,
                    "type": (e.enemyType === Enemy.Drone ? 0 : 1),
                    "x": Math.round(e.position.x * 10) / 10,
                    "y": Math.round(e.position.y * 10) / 10,
                    "z": Math.round(e.position.z * 10) / 10,
                    "yaw": Math.round(e.rotationY * 10) / 10,
                    "hp": e.health,
                    "isDead": e.isDead,
                    "state": e.state,
                    "canShoot": e.canShoot,
                    "isShooting": e.isShooting
                })
            }
        }
        networkManager.broadcastEnemiesSync(list)
    }

    function sendPickupBroadcast(category, pickupId) {
        if (networkManager && networkManager.isMultiplayer) {
            console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Pickup collected category=" + category + " id=" + pickupId)
            networkManager.sendPickupTaken(category, pickupId)
            networkManager.sendWorldEvent(category, pickupId, 1)
        }
    }

    Timer {
        id: hostEnemySyncTimer
        interval: 50 // 20 Hz
        running: networkManager && networkManager.isMultiplayer && networkManager.isHost && gameManager.isPlaying
        repeat: true
        onTriggered: root.broadcastEnemiesNow()
    }

    Timer {
        id: hostWorldSnapshotTimer
        interval: 200 // 5 Hz
        running: networkManager && networkManager.isMultiplayer && networkManager.isHost && gameManager.isPlaying
        repeat: true
        onTriggered: {
            var openDoors = []
            var dCount = levelManager.doorCount()
            for (var d = 0; d < dCount; ++d) {
                var door = levelManager.doorAt(d)
                if (door && (door.isOpen || door.isOpening)) openDoors.push(d)
            }

            var pList = allPickupsList()
            var collectedPickups = []
            for (var p = 0; p < pList.length; ++p) {
                if (pList[p] && pList[p].isCollected) collectedPickups.push(p)
            }

            var openVaults = []
            if (puzzleManager.isCraneSolved) openVaults.push(1)
            if (puzzleManager.isPowerSolved) openVaults.push(2)
            if (puzzleManager.isSecuritySolved) openVaults.push(3)
            if (puzzleManager.isCoolantSolved) openVaults.push(4)

            var relays = levelManager.powerRelays
            var destroyedTargets = []
            for (var r = 0; r < relays.length; ++r) {
                if (relays[r].destroyed) destroyedTargets.push(r)
            }

            var disabledCages = levelManager.laserCageActive ? [] : [0]

            var snapshot = {
                "openDoors": openDoors,
                "collectedPickups": collectedPickups,
                "consumedAmmoTiles": levelManager.consumedAmmoTiles(),
                "consumedShotgunAmmo": levelManager.consumedShotgunAmmoList(),
                "heavyWeaponCollected": levelManager.heavyWeaponCollected,
                "shotgunCollected": levelManager.shotgunCollected,
                "collectedKeys": levelManager.collectedKeysMask,
                "openVaults": openVaults,
                "destroyedTargets": destroyedTargets,
                "destroyedRelays": destroyedTargets,
                "laserCageActive": levelManager.laserCageActive,
                "disabledCages": disabledCages,
                "overrideCodeSolved": levelManager.overrideCodeSolved,
                "hostilesRemaining": enemyManager.activeCount,
                "missionTimeRemaining": Math.round(gameManager.timeRemaining)
            }
            networkManager.broadcastWorldSnapshot(snapshot)
        }
    }

    property bool mouseLookActive: false
    property string hitNotificationText: ""
    property color hitNotificationColor: "#ffffff"
    property bool showingPrologue: true
    property bool showingLevelBriefing: false
    property bool showingTeamSelect: false
    property real enemySpawnCountdown: 2.0
    property bool enemiesSpawnedForLevel: false

    Timer {
        id: flashTimer
        interval: 60
        onTriggered: muzzleFlash.visible = false
    }

    Timer {
        id: heavyFlashTimer
        interval: 40
        onTriggered: heavyMuzzleFlash.visible = false
    }

    Timer {
        id: shotgunFlashTimer
        interval: 70
        onTriggered: shotgunMuzzleFlash.visible = false
    }

    Timer {
        id: hitNotificationTimer
        interval: 1800
        onTriggered: root.hitNotificationText = ""
    }

    property int currentFps: 60
    property real fpsAccumTime: 0
    property int fpsFrameCount: 0
    property real frameCameraYaw: 0.0

    // ==================== ENVIRONMENTAL HAZARD: GAS LEAK (PERMANENTLY DISABLED) ====================
    readonly property bool gasLeakActive: false
    readonly property string gasLeakSectorName: ""
    readonly property real gasLeakRemainingSeconds: 0.0
    readonly property int gasLeakRepairStage: 3
    readonly property int gasLeakSector: 0
    property bool playerInGasZone: false

    Connections {
        target: levelManager
        function onGasEmergencyTriggered() {
            playSound("enemy_gunshot")
            root.hitNotificationText = "CRITICAL BIOHAZARD ALERT: TOXIC ATMOSPHERE IN " + levelManager.gasLeakRoomName + "!"
            root.hitNotificationColor = "#e74c3c"
            hitNotificationTimer.restart()
        }
        function onGasEmergencyResolved() {
            gameManager.addScore(100)
            playSound("level_clear")
            root.hitNotificationText = "EMERGENCY VENTILATION PURGE: Toxic gas neutralized! (+100 PTS)"
            root.hitNotificationColor = "#2ecc71"
            hitNotificationTimer.restart()
        }
        function onGasEmergencyFatal() {
            playSound("enemy_hit")
            root.hitNotificationText = "LETHAL SATURATION: Atmospheric failure - Squad lost!"
            root.hitNotificationColor = "#ff0000"
            hitNotificationTimer.restart()
        }
    }

    // ==================== DYNAMIC BOT REINFORCEMENT SPAWNER (LEVEL 1) ====================
    Timer {
        id: level1DroneRespawnTimer
        interval: 45000
        running: gameManager.isPlaying && levelManager.currentLevel === 1 && (!networkManager.isMultiplayer || networkManager.isHost)
        repeat: true
        onTriggered: {
            if (enemyManager.activeCount < 3) {
                var pPos = player.position
                var spawns = [
                    Qt.vector3d(850, 0, 2850),
                    Qt.vector3d(4150, 0, 2650),
                    Qt.vector3d(1050, 0, 850),
                    Qt.vector3d(3550, 0, 850),
                    Qt.vector3d(2350, 0, 2150)
                ]
                var spawned = 0
                for (var i = 0; i < spawns.length && spawned < 1; ++i) {
                    var sp = spawns[i]
                    var dx = sp.x - pPos.x
                    var dz = sp.z - pPos.z
                    if (dx * dx + dz * dz > 1200 * 1200) {
                        var canShoot = false
                        enemyManager.spawnDrone(sp, canShoot)
                        spawned++
                    }
                }
                if (spawned > 0) {
                    playSound("enemy_gunshot")
                    root.hitNotificationText = "SECURITY ALERT: Defense grid deployed reinforcement drone."
                    root.hitNotificationColor = "#e67e22"
                    hitNotificationTimer.restart()
                }
            }
        }
    }

    // ==================== HALLWAY SHADER & FLASHLIGHT CONTROLS ====================
    property bool flashlightActive: true
    property bool hallwayDarknessActive: true
    property real hallwayDarknessLevel: 0.18

    // ==================== GAME LOOP ====================
    FrameAnimation {
        id: gameLoop
        running: gameManager.isPlaying
        onTriggered: {
            root.frameCameraYaw = mainCamera.eulerRotation.y

            if (root.showingLevelBriefing) {
                inputHandler.moveForward = false
                inputHandler.moveBackward = false
                inputHandler.moveLeft = false
                inputHandler.moveRight = false
                inputHandler.syncMovement()
                if (!networkManager || !networkManager.isMultiplayer) {
                    return
                }
            }

            // Invulnerability countdown
            if (root.playerInvulnerableTimer > 0) {
                root.playerInvulnerableTimer -= frameTime
            }

            // Downed state handling & bleedout countdown
            if (root.playerIsDowned) {
                root.bleedoutTimer -= frameTime
                inputHandler.syncMovement()
                if (root.bleedoutTimer <= 0) {
                    root.playerIsDowned = false
                    player.healthSystem.setHealth(0)
                    playSound("death")
                    var remainingLiving = 0
                    if (networkManager && networkManager.isMultiplayer) {
                        var remList = networkManager.remotePlayers
                        for (var li = 0; li < remList.length; ++li) {
                            if (!remList[li].isDead && !remList[li].isDowned) remainingLiving++
                        }
                    }
                    if (remainingLiving === 0) {
                        gameManager.triggerGameOver()
                        if (networkManager && networkManager.isMultiplayer && networkManager.isHost) {
                            networkManager.broadcastMissionFailed("SQUAD_WIPED")
                        }
                    }
                }
            }

            // Revive squadmate logic (Hold [E] for 3.0s)
            if (!player.isDead && !root.playerIsDowned && networkManager && networkManager.isMultiplayer) {
                var nearDownedId = 0
                var minDownedDist = 220.0
                var remSquad = networkManager.remotePlayers
                for (var si = 0; si < remSquad.length; ++si) {
                    if (remSquad[si].isDowned && !remSquad[si].isDead) {
                        var sDist = Math.hypot(player.position.x - remSquad[si].x, player.position.z - remSquad[si].z)
                        if (sDist < minDownedDist) {
                            minDownedDist = sDist
                            nearDownedId = remSquad[si].id
                        }
                    }
                }
                root.nearbyDownedTeammateId = nearDownedId
                if (root.nearbyDownedTeammateId > 0 && inputHandler.eKeyHeld) {
                    root.reviveProgress += frameTime
                    networkManager.sendReviveProgress(root.nearbyDownedTeammateId, root.reviveProgress / 3.0)
                    if (root.reviveProgress >= 3.0) {
                        networkManager.sendPlayerRevived(root.nearbyDownedTeammateId)
                        root.reviveProgress = 0.0
                        root.hitNotificationText = "SQUADMATE REVIVED!"
                        root.hitNotificationColor = "#2ecc71"
                        hitNotificationTimer.restart()
                        playSound("pickup")
                    }
                } else if (!inputHandler.eKeyHeld) {
                    root.reviveProgress = 0.0
                }
            } else {
                root.nearbyDownedTeammateId = 0
                root.reviveProgress = 0.0
            }

            // Spectator camera tracking when dead in co-op
            if (player.isDead && networkManager && networkManager.isMultiplayer) {
                var remSpectate = networkManager.remotePlayers
                for (var spi = 0; spi < remSpectate.length; ++spi) {
                    if (!remSpectate[spi].isDead && !remSpectate[spi].isDowned) {
                        root.spectatorCameraPos = Qt.vector3d(remSpectate[spi].x, remSpectate[spi].y + 70, remSpectate[spi].z)
                        root.spectatorCameraRot = Qt.vector3d(remSpectate[spi].pitch, -remSpectate[spi].yaw, 0)
                        break
                    }
                }
            }

            // Check player in gas leak hazard zone
            if (root.gasLeakActive) {
                var px = player.position.x
                var pz = player.position.z
                root.playerInGasZone = (px >= root.gasLeakMinX && px <= root.gasLeakMaxX &&
                                        pz >= root.gasLeakMinZ && pz <= root.gasLeakMaxZ)
            } else {
                root.playerInGasZone = false
            }

            // Update overall 20-minute campaign mission timer
            if (!networkManager || !networkManager.isMultiplayer || networkManager.isHost) {
                gameManager.updateTimer(frameTime)
                if (gameManager.isTimeExpired && networkManager && networkManager.isMultiplayer && networkManager.isHost) {
                    networkManager.broadcastMissionFailed("TIME_EXPIRED")
                }
            }

            player.update(frameTime)
            sniperWeapon.update(frameTime)
            heavyWeapon.update(frameTime)
            shotgunWeapon.update(frameTime)
            gameWorld.door.update(frameTime)
            levelManager.updateGasEmergency(frameTime, player)
            if (levelManager.currentLevel === 1) {
                if (!networkManager || !networkManager.isMultiplayer) {
                    levelManager.updateSensors(frameTime, player.position, player.isSprinting, enemyManager)
                    levelManager.checkStorageAmbush(player.position, enemyManager)
                } else if (networkManager.isHost) {
                    if (!player.isDead && !root.playerIsDowned) {
                        levelManager.updateSensors(frameTime, player.position, player.isSprinting, enemyManager)
                        levelManager.checkStorageAmbush(player.position, enemyManager)
                    }
                    var rpList = networkManager.remotePlayers
                    for (var rpi = 0; rpi < rpList.length; ++rpi) {
                        var rp = rpList[rpi]
                        if (rp && !rp.isDead && !rp.isDowned) {
                            var rpPos = Qt.vector3d(rp.x, rp.y, rp.z)
                            levelManager.updateSensors(frameTime, rpPos, false, enemyManager)
                            levelManager.checkStorageAmbush(rpPos, enemyManager)
                        }
                    }
                }
            }
            levelManager.updateKeys(frameTime, player.position, !player.isDead && !root.playerIsDowned)
            levelManager.updateDoors(frameTime,
                                     player.position,
                                     player.cameraPosition,
                                     root.playerLookDirection(),
                                     gameWorld.collisionSystem,
                                     enemyManager,
                                     !player.isDead && !root.playerIsDowned)
            puzzleManager.updateInteraction(frameTime,
                                           player.cameraPosition,
                                           root.playerLookDirection(),
                                           levelManager.currentLevel,
                                           !player.isDead && !root.playerIsDowned)
            animationManager.update(frameTime)

            // Sync multiplayer state
            if (networkManager && networkManager.isMultiplayer) {
                networkManager.sendLocalPlayerState(
                    player.position.x,
                    player.position.y,
                    player.position.z,
                    player.yaw,
                    player.pitch,
                    player.isMoving,
                    (muzzleFlash.visible || heavyMuzzleFlash.visible || (shotgunMuzzleFlash && shotgunMuzzleFlash.visible)),
                    player.isCrouching,
                    player.isDead,
                    (player.healthSystem ? player.healthSystem.health : player.health),
                    player.currentWeaponIndex,
                    root.playerIsDowned
                )
            }

            // Real-time FPS metric
            root.fpsFrameCount++
            root.fpsAccumTime += frameTime
            if (root.fpsAccumTime >= 0.5) {
                root.currentFps = Math.max(1, Math.round(root.fpsFrameCount / root.fpsAccumTime))
                root.fpsFrameCount = 0
                root.fpsAccumTime = 0
            }

            // Delayed enemy spawning: Spawns enemies 2.0 seconds after entering active gameplay
            if (!root.enemiesSpawnedForLevel && root.enemySpawnCountdown > 0) {
                root.enemySpawnCountdown -= frameTime
                if (root.enemySpawnCountdown <= 0) {
                    root.enemySpawnCountdown = 0
                    root.enemiesSpawnedForLevel = true
                    if (!networkManager || !networkManager.isMultiplayer || networkManager.isHost) {
                        root.spawnEnemiesForLevel()
                        root.hitNotificationText = "ALERT: ENEMY PATROLS DETECTED!"
                        root.hitNotificationColor = "#e67e22"
                        hitNotificationTimer.restart()
                        playSound("enemy_hit")
                    }
                }
            }

            // Update enemies: Single-player uses standard AI, Host runs multi-target authoritative AI, Clients interpolate
            if (!networkManager || !networkManager.isMultiplayer) {
                enemyManager.updateAll(frameTime, player.position, player, gameManager)
            } else if (networkManager.isHost) {
                enemyManager.updateAllMultiplayer(frameTime, player.position, player, gameManager, root.playerIsDowned)
            } else {
                enemyManager.updateRemoteEnemies(frameTime, player.position)
                enemyManager.updateNearestEnemy(player.position)
            }

            // Update Boss Arena (Level 3 spawner and vent status)
            bossArena.update(frameTime, enemyManager, levelManager)

            // Check exit tile reach
            levelManager.checkExitReached(player.position, !player.isDead && !root.playerIsDowned)

            // Co-op Elevator Extraction Tracking
            if (networkManager && networkManager.isMultiplayer) {
                var exitPos = levelManager.exitCenterPosition
                var myDist = Math.hypot(player.position.x - exitPos.x, player.position.z - exitPos.z)
                var inElev = (!player.isDead && !root.playerIsDowned && myDist < 300.0)
                var inCount = inElev ? 1 : 0
                var livingCount = (player.isDead || root.playerIsDowned) ? 0 : 1

                var remElev = networkManager.remotePlayers
                for (var ep = 0; ep < remElev.length; ++ep) {
                    if (!remElev[ep].isDead && !remElev[ep].isDowned) {
                        livingCount++
                        var rpDist = Math.hypot(remElev[ep].x - exitPos.x, remElev[ep].z - exitPos.z)
                        if (rpDist < 300.0) inCount++
                    }
                }

                root.elevatorInCount = inCount
                root.elevatorNeededCount = Math.max(1, livingCount)

                if (networkManager.isHost) {
                    networkManager.sendElevatorStatus(inCount, root.elevatorNeededCount)
                    var keysReady = (levelManager.keysCollectedCount >= 4 || levelManager.currentLevel === 3)
                    if (keysReady && inCount >= root.elevatorNeededCount && livingCount > 0) {
                        root.elevatorCountdown += frameTime
                        if (root.elevatorCountdown >= 3.0) {
                            root.elevatorCountdown = 0.0
                            networkManager.broadcastFloorComplete(levelManager.currentLevel + 1)
                            advanceToNextLevel()
                        }
                    } else {
                        root.elevatorCountdown = 0.0
                    }
                }

                if (levelManager.keysCollectedCount >= 4 || levelManager.currentLevel === 3) {
                    if (root.elevatorInCount >= root.elevatorNeededCount) {
                        root.elevatorPromptText = "ALL SQUAD IN ELEVATOR — EXTRACTING IN " + Math.max(0, 3.0 - root.elevatorCountdown).toFixed(1) + "s"
                    } else if (root.elevatorInCount > 0) {
                        root.elevatorPromptText = "EXTRACTION READY — WAITING FOR SQUAD [" + root.elevatorInCount + "/" + root.elevatorNeededCount + " IN ELEVATOR]"
                    } else {
                        root.elevatorPromptText = ""
                    }
                } else {
                    root.elevatorPromptText = ""
                }
            }

            // Check trigger traps every frame (Stage V6 crossfire ambush) - Host authoritative
            if (!networkManager || !networkManager.isMultiplayer || networkManager.isHost) {
                levelManager.checkTriggerTrap(player.position, player.yaw)
            }

            pickupFood.update(frameTime)
            pickupBandage.update(frameTime)
            pickupMedkit.update(frameTime)
            pickupExtraBandage.update(frameTime)
            pickupExtraFood.update(frameTime)
            pickupExtraMedkit.update(frameTime)

            // Health & Item Pickups Collection
            if (!pickupFood.isCollected && pickupFood.checkCollection(player.position)) {
                player.inventory.addItem(pickupFood.itemType, 1)
                root.sendPickupBroadcast("pickup", 0)
                root.hitNotificationText = "COLLECTED FOOD PACK (+20 HP) [PRESS 1]"
                root.hitNotificationColor = "#2ecc71"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
            if (!pickupBandage.isCollected && pickupBandage.checkCollection(player.position)) {
                player.inventory.addItem(pickupBandage.itemType, 1)
                root.sendPickupBroadcast("pickup", 1)
                root.hitNotificationText = "COLLECTED BANDAGE (+30 HP) [PRESS 2]"
                root.hitNotificationColor = "#3498db"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
            if (!pickupMedkit.isCollected && pickupMedkit.checkCollection(player.position)) {
                player.inventory.addItem(pickupMedkit.itemType, 1)
                root.sendPickupBroadcast("pickup", 2)
                root.hitNotificationText = "COLLECTED MEDKIT (+50 HP) [PRESS 3]"
                root.hitNotificationColor = "#e74c3c"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
            if (!pickupExtraBandage.isCollected && pickupExtraBandage.checkCollection(player.position)) {
                player.inventory.addItem(pickupExtraBandage.itemType, 1)
                root.sendPickupBroadcast("pickup", 3)
                root.hitNotificationText = "COLLECTED BANDAGE (+30 HP) [PRESS 2]"
                root.hitNotificationColor = "#3498db"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
            if (!pickupExtraFood.isCollected && pickupExtraFood.checkCollection(player.position)) {
                player.inventory.addItem(pickupExtraFood.itemType, 1)
                root.sendPickupBroadcast("pickup", 4)
                root.hitNotificationText = "COLLECTED FOOD PACK (+20 HP) [PRESS 1]"
                root.hitNotificationColor = "#2ecc71"
                hitNotificationTimer.restart()
                playSound("pickup")
            }
            if (!pickupExtraMedkit.isCollected && pickupExtraMedkit.checkCollection(player.position)) {
                player.inventory.addItem(pickupExtraMedkit.itemType, 1)
                root.sendPickupBroadcast("pickup", 5)
                root.hitNotificationText = "COLLECTED MEDKIT (+50 HP) [PRESS 3]"
                root.hitNotificationColor = "#e74c3c"
                hitNotificationTimer.restart()
                playSound("pickup")
            }

            // Level 1 Extra Pickups Collection (including Spawn Room)
            if (levelManager.currentLevel === 1) {
                for (var pi = 0; pi < l1ExtraPickups.length; ++pi) {
                    var pItem = l1ExtraPickups[pi]
                    if (!pItem) continue
                    pItem.update(frameTime)
                    if (!pItem.isCollected && pItem.checkCollection(player.position)) {
                        player.inventory.addItem(pItem.itemType, 1)
                        root.sendPickupBroadcast("pickup", 6 + pi)
                        var pName = (pItem.itemType === Inventory.FoodPack) ? "FOOD PACK (+20 HP) [PRESS 1]"
                                  : ((pItem.itemType === Inventory.Bandage) ? "BANDAGE (+30 HP) [PRESS 2]"
                                  : "MEDKIT (+50 HP) [PRESS 3]")
                        var pColor = (pItem.itemType === Inventory.FoodPack) ? "#2ecc71"
                                   : ((pItem.itemType === Inventory.Bandage) ? "#3498db" : "#e74c3c")
                        root.hitNotificationText = "COLLECTED " + pName
                        root.hitNotificationColor = pColor
                        hitNotificationTimer.restart()
                        playSound("pickup")
                    }
                }
            }

            // Level 3 Spawn Room Pickups Collection
            if (levelManager.currentLevel === 3) {
                for (var l3i = 0; l3i < l3SpawnPickups.length; ++l3i) {
                    var l3Item = l3SpawnPickups[l3i]
                    if (!l3Item) continue
                    l3Item.update(frameTime)
                    if (!l3Item.isCollected && l3Item.checkCollection(player.position)) {
                        player.inventory.addItem(l3Item.itemType, 1)
                        root.sendPickupBroadcast("pickup", 22 + l3i)
                        var l3Name = (l3Item.itemType === Inventory.FoodPack) ? "FOOD PACK (+20 HP) [PRESS 1]"
                                   : ((l3Item.itemType === Inventory.Bandage) ? "BANDAGE (+30 HP) [PRESS 2]"
                                   : "MEDKIT (+50 HP) [PRESS 3]")
                        var l3Color = (l3Item.itemType === Inventory.FoodPack) ? "#2ecc71"
                                    : ((l3Item.itemType === Inventory.Bandage) ? "#3498db" : "#e74c3c")
                        root.hitNotificationText = "COLLECTED " + l3Name
                        root.hitNotificationColor = l3Color
                        hitNotificationTimer.restart()
                        playSound("pickup")
                    }
                }
            }

            // Tile 7: Heavy Weapon (Plasma Repeater) Collection
            if (levelManager.consumeHeavyWeaponTile(player.position.x, player.position.z)) {
                player.giveHeavyWeapon()
                root.sendPickupBroadcast("heavy_weapon", 0)
                root.hitNotificationText = "ACQUIRED: PLASMA REPEATER! [PRESS Q TO SWITCH]"
                root.hitNotificationColor = "#00e5ff"
                hitNotificationTimer.restart()
                playSound("pickup")
            }

            // Shotgun Pickup Collection (Level 2)
            if (levelManager.consumeShotgunTile(player.position.x, player.position.z)) {
                player.giveShotgun()
                root.sendPickupBroadcast("shotgun", 0)
                root.hitNotificationText = "ACQUIRED: TACTICAL SHOTGUN! [1 SHELL / HIGH DAMAGE]"
                root.hitNotificationColor = "#ff5722"
                hitNotificationTimer.restart()
                playSound("pickup")
            }

            // Shotgun Ammo Pickup Collection (Level 2 Cartridges)
            var shotgunCartridgeIdx = levelManager.consumeShotgunAmmoTile(player.position.x, player.position.z)
            if (shotgunCartridgeIdx >= 0) {
                shotgunWeapon.addReserveAmmo(4)
                root.sendPickupBroadcast("shotgun_ammo", shotgunCartridgeIdx)
                root.hitNotificationText = "COLLECTED SHOTGUN CARTRIDGES (+4 SHELLS)"
                root.hitNotificationColor = "#ffd700"
                hitNotificationTimer.restart()
                playSound("pickup")
            }

            // Tile 5: Ammo Pickups Collection
            if (levelManager.consumeAmmoTile(player.position.x, player.position.z)) {
                var sniperGain = (levelManager.currentLevel === 3 && gameManager.difficultyName === "EASY") ? 10 : 5
                sniperWeapon.addReserveAmmo(sniperGain)
                if (player.hasHeavyWeapon) {
                    heavyWeapon.addReserveAmmo(30)
                    root.hitNotificationText = "COLLECTED AMMO CACHE (+" + sniperGain + " SNIPER, +30 PLASMA)"
                } else {
                    root.hitNotificationText = "COLLECTED AMMO CACHE (+" + sniperGain + " SNIPER ROUNDS)"
                }
                root.hitNotificationColor = "#f1c40f"
                hitNotificationTimer.restart()
                playSound("pickup")
            }

            // Level 1 Loading Bay Encounter Trigger - Host authoritative
            if (!networkManager || !networkManager.isMultiplayer || networkManager.isHost) {
                var someoneInLoadingBay = (!player.isDead && !root.playerIsDowned && levelManager.isInLoadingBay(player.position.x, player.position.z))
                if (!someoneInLoadingBay && networkManager && networkManager.isMultiplayer && networkManager.isHost) {
                    var lbPlayers = networkManager.remotePlayers
                    for (var lbi = 0; lbi < lbPlayers.length; ++lbi) {
                        var lbp = lbPlayers[lbi]
                        if (lbp && !lbp.isDead && !lbp.isDowned && levelManager.isInLoadingBay(lbp.x, lbp.z)) {
                            someoneInLoadingBay = true
                            break
                        }
                    }
                }
                if (someoneInLoadingBay) {
                    if (levelManager.triggerLoadingBay()) {
                        root.hitNotificationText = "ALERT: LOADING BAY BREACHED! ENEMY DRONE WAVE INCOMING!"
                        root.hitNotificationColor = "#e74c3c"
                        hitNotificationTimer.restart()
                        var lbCount = levelManager.loadingBayDroneSpawnCount()
                        for (var j = 0; j < lbCount; ++j) {
                            enemyManager.spawnDrone(levelManager.loadingBayDroneSpawn(j))
                        }
                    }
                }
            }
        }
    }

    // ==================== 3D SCENE ====================
    View3D {
        id: view3D
        anchors.fill: parent

        environment: SceneEnvironment {
            clearColor: "#080a0e"
            backgroundMode: SceneEnvironment.Color
            antialiasingMode: SceneEnvironment.NoAA
            effects: root.hallwayDarknessActive ? [ darkHallwayEffect ] : []
        }

        // ==================== ATMOSPHERIC DARK HALLWAY POST-PROCESSING SHADER ====================
        Effect {
            id: darkHallwayEffect

            property real uDarkness: (levelManager && levelManager.currentLevel === 3) ? 0.08 : (root.hallwayDarknessActive ? root.hallwayDarknessLevel : 0.0)
            property real uVignetteStrength: (levelManager && levelManager.currentLevel === 3) ? 0.15 : 0.28
            property real uVignetteRadius: 0.95
            property real uVignetteSmoothness: 0.55
            property real uContrast: (levelManager && levelManager.currentLevel === 3) ? 1.02 : 1.05
            property real uFlashlightOn: root.flashlightActive ? 1.0 : 0.0
            property real uFlashlightRadius: 0.65
            property real uFlashlightIntensity: 0.35
            property real uScanlines: 0.10

            Shader {
                id: darkVert
                stage: Shader.Vertex
                shader: "dark_hallway.vert"
            }
            Shader {
                id: darkFrag
                stage: Shader.Fragment
                shader: "dark_hallway.frag"
            }
            passes: Pass {
                shaders: [ darkVert, darkFrag ]
            }
        }

        PerspectiveCamera {
            id: mainCamera
            position: root.playerIsDowned ? Qt.vector3d(player.position.x, player.position.y + 18, player.position.z)
                                         : ((player.isDead && networkManager && networkManager.isMultiplayer) ? root.spectatorCameraPos : player.cameraPosition)
            eulerRotation: (player.isDead && networkManager && networkManager.isMultiplayer) ? root.spectatorCameraRot : player.cameraRotation
            fieldOfView: root.activeWeapon.currentFov
            clipNear: 5
            clipFar: 5000

            // ==================== TACTICAL FLASHLIGHT ON CAMERA ====================
            SpotLight {
                id: playerFlashlight
                position: Qt.vector3d(0, 0, 0)
                eulerRotation: Qt.vector3d(0, 0, 0)
                color: "#e8f4fc"
                brightness: 9.0
                coneAngle: 55
                innerConeAngle: 30
                visible: root.flashlightActive
                castsShadow: false
            }

            PointLight {
                id: playerFlashlightNear
                position: Qt.vector3d(0, 0, -30)
                color: "#d0e8fc"
                brightness: 2.2
                visible: root.flashlightActive
            }

            // 1. 3D Voxel AK-47 Style Rifle (Sniper Weapon) in player hands
            Node {
                id: weaponHolder
                position: Qt.vector3d(18, -14, -38)
                eulerRotation: Qt.vector3d(0, 180, 0)
                visible: player.currentWeaponIndex === 0 && !sniperWeapon.isAiming

                SequentialAnimation {
                    id: recoilAnim
                    NumberAnimation { target: weaponHolder; property: "position.z"; to: -28; duration: 60; easing.type: Easing.OutQuad }
                    NumberAnimation { target: weaponHolder; property: "position.z"; to: -38; duration: 250; easing.type: Easing.OutCubic }
                }

                // ==================== PROCEDURAL AK-47 RELOAD ANIMATION (~2.0s) ====================
                SequentialAnimation {
                    id: akReloadAnim
                    running: sniperWeapon.isReloading
                    loops: 1

                    // Phase 1 — Cant & Rock-Out Mag (0.0s – 0.45s = 450 ms)
                    ParallelAnimation {
                        // Tilt the rifle inward so the magazine well is clearly visible
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.z"; to: 25; duration: 450; easing.type: Easing.OutQuad }
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.x"; to: 12; duration: 450; easing.type: Easing.OutQuad }
                        NumberAnimation { target: weaponHolder; property: "position.y"; to: -16; duration: 450; easing.type: Easing.OutQuad }
                        NumberAnimation { target: weaponHolder; property: "position.x"; to: 15; duration: 450; easing.type: Easing.OutQuad }

                        // Rotate curved magazine forward (~-22°) and drop downward out of receiver
                        NumberAnimation { target: rifleMagazineNode; property: "eulerRotation.x"; to: -22; duration: 320; easing.type: Easing.InQuad }
                        NumberAnimation { target: rifleMagazineNode; property: "position.y"; to: -28; duration: 450; easing.type: Easing.InQuad }
                        NumberAnimation { target: rifleMagazineNode; property: "opacity"; to: 0.0; duration: 450; easing.type: Easing.InQuad }
                    }

                    // Phase 2 — Rock-In Fresh Magazine (0.45s – 1.15s = 700 ms)
                    ScriptAction {
                        script: {
                            rifleMagazineNode.position = Qt.vector3d(0, -25, 4);
                            rifleMagazineNode.eulerRotation = Qt.vector3d(-20, 0, 0);
                            rifleMagazineNode.opacity = 1.0;
                        }
                    }
                    ParallelAnimation {
                        // Bring fresh curved magazine up from below, hook into mag well, rock backward into place
                        NumberAnimation { target: rifleMagazineNode; property: "position.y"; to: 0; duration: 650; easing.type: Easing.OutQuad }
                        NumberAnimation { target: rifleMagazineNode; property: "position.z"; to: 0; duration: 650; easing.type: Easing.OutQuad }
                        NumberAnimation { target: rifleMagazineNode; property: "eulerRotation.x"; to: 0; duration: 650; easing.type: Easing.OutBack }

                        // Maintain canted inspection posture
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.z"; to: 22; duration: 650; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.x"; to: 10; duration: 650; easing.type: Easing.InOutQuad }
                    }
                    // Subtle upward weapon bump on mag lock-in
                    SequentialAnimation {
                        NumberAnimation { target: weaponHolder; property: "position.y"; to: -13.5; duration: 25; easing.type: Easing.OutQuad }
                        NumberAnimation { target: weaponHolder; property: "position.y"; to: -15.0; duration: 25; easing.type: Easing.InQuad }
                    }

                    // Phase 3 — Right-Side Charging Handle Rack (1.15s – 1.60s = 450 ms)
                    ParallelAnimation {
                        // Tilt rifle slightly left (eulerRotation.z ~ -15) so right-side charging handle is visible
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.z"; to: -15; duration: 220; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.x"; to: 5; duration: 220; easing.type: Easing.InOutQuad }
                        NumberAnimation { target: weaponHolder; property: "position.y"; to: -15; duration: 220; easing.type: Easing.InOutQuad }

                        // Pull charging handle sharply backward along receiver
                        NumberAnimation { target: rifleChargingHandleNode; property: "position.z"; to: -10; duration: 220; easing.type: Easing.OutQuad }
                    }
                    ParallelAnimation {
                        // Snap charging handle forward
                        NumberAnimation { target: rifleChargingHandleNode; property: "position.z"; to: 2.0; duration: 110; easing.type: Easing.InQuad }
                        // Quick micro-jolt on weapon body
                        SequentialAnimation {
                            NumberAnimation { target: weaponHolder; property: "position.z"; to: -41; duration: 55; easing.type: Easing.OutQuad }
                            NumberAnimation { target: weaponHolder; property: "position.z"; to: -38; duration: 55; easing.type: Easing.InQuad }
                        }
                    }
                    PauseAnimation { duration: 120 }
                    // Commit ammo at exact moment Phase 3 completes!
                    ScriptAction {
                        script: {
                            sniperWeapon.commitReload();
                        }
                    }

                    // Phase 4 — Return to Ready Stance (1.60s – 2.0s = 400 ms)
                    ParallelAnimation {
                        NumberAnimation { target: weaponHolder; property: "position.x"; to: 18; duration: 400; easing.type: Easing.OutCubic }
                        NumberAnimation { target: weaponHolder; property: "position.y"; to: -14; duration: 400; easing.type: Easing.OutCubic }
                        NumberAnimation { target: weaponHolder; property: "position.z"; to: -38; duration: 400; easing.type: Easing.OutCubic }
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.x"; to: 0; duration: 400; easing.type: Easing.OutCubic }
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.y"; to: 180; duration: 400; easing.type: Easing.OutCubic }
                        NumberAnimation { target: weaponHolder; property: "eulerRotation.z"; to: 0; duration: 400; easing.type: Easing.OutCubic }
                    }
                }

                // --- AK-47 RECEIVER (Stamped Gunmetal Steel) ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.045, 0.07, 0.28)
                    materials: [ PrincipledMaterial { baseColor: "#25282f"; metalness: 0.75; roughness: 0.45 } ]
                }

                // --- AK-47 DUST COVER (Top Receiver) ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.042, 0.025, 0.25)
                    position: Qt.vector3d(0, 4.2, -1.0)
                    materials: [ PrincipledMaterial { baseColor: "#1a1d22"; metalness: 0.8; roughness: 0.35 } ]
                }

                // --- AK-47 WOODEN SHOULDER STOCK ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.038, 0.08, 0.25)
                    position: Qt.vector3d(0, -2.5, -24)
                    eulerRotation: Qt.vector3d(-6, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#793c18"; roughness: 0.65 } ]
                }
                // Steel Buttplate
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.040, 0.088, 0.025)
                    position: Qt.vector3d(0, -3.8, -36)
                    eulerRotation: Qt.vector3d(-6, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#141619"; metalness: 0.85; roughness: 0.4 } ]
                }

                // --- AK-47 WOODEN PISTOL GRIP ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.035, 0.09, 0.045)
                    position: Qt.vector3d(0, -6.8, -7)
                    eulerRotation: Qt.vector3d(-18, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#6c3515"; roughness: 0.65 } ]
                }

                // Magazine Sub-Mesh Node (Separated for procedural reload)
                Node {
                    id: rifleMagazineNode
                    position: Qt.vector3d(0, 0, 0)
                    eulerRotation: Qt.vector3d(0, 0, 0)
                    opacity: 1.0

                    // --- AK-47 CURVED BANANA MAGAZINE (Upper Section) ---
                    Model {
                        source: "#Cube"
                        scale: Qt.vector3d(0.036, 0.10, 0.07)
                        position: Qt.vector3d(0, -6.5, 4)
                        eulerRotation: Qt.vector3d(10, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#1b1d21"; metalness: 0.7; roughness: 0.5 } ]
                    }
                    // --- AK-47 CURVED BANANA MAGAZINE (Lower Curved Section) ---
                    Model {
                        source: "#Cube"
                        scale: Qt.vector3d(0.034, 0.09, 0.065)
                        position: Qt.vector3d(0, -13.2, 7.5)
                        eulerRotation: Qt.vector3d(22, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#17191d"; metalness: 0.7; roughness: 0.5 } ]
                    }
                }

                // --- AK-47 WOODEN LOWER HANDGUARD ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.046, 0.048, 0.18)
                    position: Qt.vector3d(0, -0.6, 21)
                    materials: [ PrincipledMaterial { baseColor: "#7e401c"; roughness: 0.65 } ]
                }

                // --- AK-47 WOODEN UPPER GAS TUBE HANDGUARD ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.040, 0.032, 0.16)
                    position: Qt.vector3d(0, 3.2, 20)
                    materials: [ PrincipledMaterial { baseColor: "#723918"; roughness: 0.65 } ]
                }

                // --- AK-47 GAS BLOCK ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.030, 0.052, 0.04)
                    position: Qt.vector3d(0, 2.6, 31)
                    materials: [ PrincipledMaterial { baseColor: "#22252a"; metalness: 0.8; roughness: 0.4 } ]
                }

                // --- AK-47 LONG STEEL BARREL ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.022, 0.022, 0.42)
                    position: Qt.vector3d(0, 0.6, 35)
                    materials: [ PrincipledMaterial { baseColor: "#16181b"; metalness: 0.9; roughness: 0.3 } ]
                }

                // --- AK-47 FRONT SIGHT TOWER & POST ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.026, 0.062, 0.035)
                    position: Qt.vector3d(0, 3.4, 49)
                    materials: [ PrincipledMaterial { baseColor: "#1a1c20"; metalness: 0.8; roughness: 0.4 } ]
                }

                // --- AK-47 SLANTED COMPENSATOR / MUZZLE BRAKE ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.026, 0.026, 0.05)
                    position: Qt.vector3d(0, 0.6, 55)
                    materials: [ PrincipledMaterial { baseColor: "#121417"; metalness: 0.8; roughness: 0.4 } ]
                }

                // --- AK-47 BOLT CARRIER / CHARGING HANDLE ---
                Node {
                    id: rifleChargingHandleNode
                    position: Qt.vector3d(-2.8, 1.2, 2.0)

                    Model {
                        source: "#Cube"
                        scale: Qt.vector3d(0.03, 0.018, 0.028)
                        materials: [ PrincipledMaterial { baseColor: "#9aa0a6"; metalness: 0.95; roughness: 0.2 } ]
                    }
                }

                // --- TACTICAL SNIPER SCOPE SYSTEM ---
                // Scope Mount
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.024, 0.028, 0.16)
                    position: Qt.vector3d(0, 5.8, -2)
                    materials: [ PrincipledMaterial { baseColor: "#181a1d"; metalness: 0.8 } ]
                }
                // Main Scope Tube
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.034, 0.034, 0.28)
                    position: Qt.vector3d(0, 8.2, -1)
                    materials: [ PrincipledMaterial { baseColor: "#121316"; metalness: 0.85; roughness: 0.3 } ]
                }
                // Front Objective Bell
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.044, 0.044, 0.06)
                    position: Qt.vector3d(0, 8.2, 12)
                    materials: [ PrincipledMaterial { baseColor: "#181a1d"; metalness: 0.8 } ]
                }
                // Coated Optical Blue Lens
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.036, 0.036, 0.01)
                    position: Qt.vector3d(0, 8.2, 15)
                    materials: [ PrincipledMaterial { baseColor: "#00b0ff"; roughness: 0.1 } ]
                }

                // Muzzle Flash Effect
                Model {
                    id: muzzleFlash
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.12, 0.12)
                    position: Qt.vector3d(0, 0.6, 58)
                    visible: false
                    materials: [ PrincipledMaterial { baseColor: "#ffcc00"; lighting: PrincipledMaterial.NoLighting } ]
                }
                PointLight {
                    id: sniperFlashLight
                    position: Qt.vector3d(0, 0.6, 58)
                    color: "#ffcc00"
                    brightness: 8.0
                    visible: muzzleFlash.visible
                }
            }

            // 2. 3D Voxel Heavy Sci-Fi Plasma Cannon / Repeater in player hands
            Node {
                id: heavyWeaponHolder
                position: Qt.vector3d(18, -14, -36)
                eulerRotation: Qt.vector3d(0, 180, 0)
                visible: player.currentWeaponIndex === 1 && !heavyWeapon.isAiming

                SequentialAnimation {
                    id: heavyRecoilAnim
                    NumberAnimation { target: heavyWeaponHolder; property: "position.z"; to: -30; duration: 40; easing.type: Easing.OutQuad }
                    NumberAnimation { target: heavyWeaponHolder; property: "position.z"; to: -36; duration: 110; easing.type: Easing.OutQuad }
                }

                SequentialAnimation {
                    id: heavyReloadAnim
                    running: heavyWeapon.isReloading
                    loops: Animation.Infinite
                    NumberAnimation { target: heavyWeaponHolder; property: "eulerRotation.z"; to: -15; duration: 300; easing.type: Easing.OutQuad }
                    NumberAnimation { target: heavyWeaponHolder; property: "position.y"; to: -20; duration: 300; easing.type: Easing.OutQuad }
                    NumberAnimation { target: heavyWeaponHolder; property: "eulerRotation.z"; to: 0; duration: 300; easing.type: Easing.InOutQuad }
                    NumberAnimation { target: heavyWeaponHolder; property: "position.y"; to: -14; duration: 300; easing.type: Easing.OutQuad }
                }

                // --- MAIN HEAVY CHASSIS (Carbon-Titanium Composite) ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.065, 0.09, 0.34)
                    materials: [ PrincipledMaterial { baseColor: "#151921"; roughness: 0.35; metalness: 0.85 } ]
                }

                // --- UPPER RADIATOR & HEAT SHROUD ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.055, 0.035, 0.28)
                    position: Qt.vector3d(0, 5.2, -1)
                    materials: [ PrincipledMaterial { baseColor: "#0f1218"; roughness: 0.5 } ]
                }

                // --- REINFORCED SKELETAL STOCK ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.055, 0.085, 0.22)
                    position: Qt.vector3d(0, -2.0, -22)
                    materials: [ PrincipledMaterial { baseColor: "#11141a"; roughness: 0.6 } ]
                }

                // --- TACTICAL COMBAT GRIP ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.038, 0.095, 0.05)
                    position: Qt.vector3d(0, -6.8, -7)
                    eulerRotation: Qt.vector3d(-16, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#0a0c10"; roughness: 0.8 } ]
                }

                // --- SUPERCHARGED GLOWING PLASMA BATTERY CORE ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.048, 0.052, 0.16)
                    position: Qt.vector3d(0, -4.5, 7)
                    materials: [ PrincipledMaterial { baseColor: "#00e5ff"; lighting: PrincipledMaterial.NoLighting } ]
                }
                // Magnetic Cell Containment Brackets
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.056, 0.060, 0.025)
                    position: Qt.vector3d(0, -4.5, 3)
                    materials: [ PrincipledMaterial { baseColor: "#222731"; metalness: 0.8 } ]
                }
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.056, 0.060, 0.025)
                    position: Qt.vector3d(0, -4.5, 11)
                    materials: [ PrincipledMaterial { baseColor: "#222731"; metalness: 0.8 } ]
                }

                // --- TWIN PLASMA ACCELERATOR RAILS (Top & Bottom) ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.030, 0.030, 0.38)
                    position: Qt.vector3d(0, 2.2, 28)
                    materials: [ PrincipledMaterial { baseColor: "#1a222d"; roughness: 0.3; metalness: 0.9 } ]
                }
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.030, 0.030, 0.38)
                    position: Qt.vector3d(0, -2.0, 28)
                    materials: [ PrincipledMaterial { baseColor: "#1a222d"; roughness: 0.3; metalness: 0.9 } ]
                }

                // --- 3x GLOWING MAGNETIC INDUCTION COILS ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.058, 0.064, 0.025)
                    position: Qt.vector3d(0, 0.1, 19)
                    materials: [ PrincipledMaterial { baseColor: "#00f0ff"; lighting: PrincipledMaterial.NoLighting } ]
                }
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.055, 0.060, 0.025)
                    position: Qt.vector3d(0, 0.1, 29)
                    materials: [ PrincipledMaterial { baseColor: "#00e5ff"; lighting: PrincipledMaterial.NoLighting } ]
                }
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.052, 0.056, 0.025)
                    position: Qt.vector3d(0, 0.1, 39)
                    materials: [ PrincipledMaterial { baseColor: "#00b0ff"; lighting: PrincipledMaterial.NoLighting } ]
                }

                // --- PLASMA PROJECTOR MUZZLE NOZZLE ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.054, 0.062, 0.05)
                    position: Qt.vector3d(0, 0.1, 46)
                    materials: [ PrincipledMaterial { baseColor: "#15181e"; metalness: 0.85; roughness: 0.4 } ]
                }
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.032, 0.040, 0.015)
                    position: Qt.vector3d(0, 0.1, 48.5)
                    materials: [ PrincipledMaterial { baseColor: "#76ffff"; lighting: PrincipledMaterial.NoLighting } ]
                }

                // --- TOP HOLOGRAPHIC OPTIC HOUSING & EMITTER ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.032, 0.036, 0.14)
                    position: Qt.vector3d(0, 7.8, 1)
                    materials: [ PrincipledMaterial { baseColor: "#181d24"; roughness: 0.6 } ]
                }
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.028, 0.028, 0.01)
                    position: Qt.vector3d(0, 8.8, 6.5)
                    materials: [ PrincipledMaterial { baseColor: "#00e5ff"; lighting: PrincipledMaterial.NoLighting } ]
                }

                // Plasma Muzzle Flash & Light
                Model {
                    id: heavyMuzzleFlash
                    source: "#Cube"
                    scale: Qt.vector3d(0.14, 0.14, 0.14)
                    position: Qt.vector3d(0, 0.1, 51)
                    visible: false
                    materials: [ PrincipledMaterial { baseColor: "#00e5ff"; lighting: PrincipledMaterial.NoLighting } ]
                }
                PointLight {
                    id: heavyFlashLight
                    position: Qt.vector3d(0, 0.1, 51)
                    color: "#00e5ff"
                    brightness: 9.0
                    visible: heavyMuzzleFlash.visible
                }
            }

            // 3. 3D Voxel Tactical Breach Shotgun in player hands
            Node {
                id: shotgunHolder
                position: Qt.vector3d(18, -14, -36)
                eulerRotation: Qt.vector3d(0, 180, 0)
                visible: player.currentWeaponIndex === 2 && !shotgunWeapon.isAiming

                SequentialAnimation {
                    id: shotgunRecoilAnim
                    NumberAnimation { target: shotgunHolder; property: "position.z"; to: -24; duration: 45; easing.type: Easing.OutQuad }
                    NumberAnimation { target: shotgunHolder; property: "eulerRotation.x"; to: -14; duration: 45; easing.type: Easing.OutQuad }
                    NumberAnimation { target: shotgunHolder; property: "position.z"; to: -36; duration: 180; easing.type: Easing.OutQuad }
                    NumberAnimation { target: shotgunHolder; property: "eulerRotation.x"; to: 0; duration: 180; easing.type: Easing.OutQuad }
                }

                // ==================== PROCEDURAL BREAK-ACTION SHOTGUN RELOAD (~1.6s) ====================
                SequentialAnimation {
                    id: shotgunReloadAnim
                    running: shotgunWeapon.isReloading
                    loops: 1

                    // Phase 1 — Break Open Barrel (0.0s – 0.35s = 350 ms)
                    ParallelAnimation {
                        // Pitch the shotgun slightly down/inward
                        NumberAnimation { target: shotgunHolder; property: "eulerRotation.x"; to: 16; duration: 350; easing.type: Easing.OutQuad }
                        NumberAnimation { target: shotgunHolder; property: "eulerRotation.z"; to: -12; duration: 350; easing.type: Easing.OutQuad }
                        NumberAnimation { target: shotgunHolder; property: "position.y"; to: -18; duration: 350; easing.type: Easing.OutQuad }

                        // Hinge the barrel sub-mesh downward around breech pivot (eulerRotation.x ~ -38°)
                        NumberAnimation { target: shotgunBarrelAssembly; property: "eulerRotation.x"; to: -38; duration: 350; easing.type: Easing.OutQuad }
                    }

                    // Phase 2 — Eject Spent Shell (0.35s – 0.65s = 300 ms)
                    ScriptAction {
                        script: {
                            spentShellNode.position = Qt.vector3d(0, 1.0, 13);
                            spentShellNode.eulerRotation = Qt.vector3d(-38, 0, 0);
                            spentShellNode.opacity = 1.0;
                            spentShellNode.visible = true;
                        }
                    }
                    ParallelAnimation {
                        // Pop spent shell backward and upward out of open breech (z/y arc + fade out)
                        NumberAnimation { target: spentShellNode; property: "position.z"; to: -12; duration: 300; easing.type: Easing.OutQuad }
                        NumberAnimation { target: spentShellNode; property: "position.y"; to: 9; duration: 160; easing.type: Easing.OutQuad }
                        NumberAnimation { target: spentShellNode; property: "eulerRotation.x"; to: -120; duration: 300; easing.type: Easing.Linear }
                        NumberAnimation { target: spentShellNode; property: "opacity"; to: 0.0; duration: 300; easing.type: Easing.InQuad }

                        // Slight recoil nudge on weapon body
                        SequentialAnimation {
                            NumberAnimation { target: shotgunHolder; property: "position.z"; to: -38; duration: 100; easing.type: Easing.OutQuad }
                            NumberAnimation { target: shotgunHolder; property: "position.z"; to: -36; duration: 200; easing.type: Easing.OutQuad }
                        }
                    }
                    ScriptAction { script: spentShellNode.visible = false; }

                    // Phase 3 — Load Fresh Cartridge (0.65s – 1.15s = 500 ms)
                    ScriptAction {
                        script: {
                            freshCartridgeNode.position = Qt.vector3d(2, 8, -6);
                            freshCartridgeNode.eulerRotation = Qt.vector3d(-38, 0, 0);
                            freshCartridgeNode.opacity = 1.0;
                            freshCartridgeNode.visible = true;
                        }
                    }
                    ParallelAnimation {
                        // Slide fresh cartridge smoothly forward into open chamber until seated
                        NumberAnimation { target: freshCartridgeNode; property: "position.x"; to: 0; duration: 500; easing.type: Easing.OutCubic }
                        NumberAnimation { target: freshCartridgeNode; property: "position.y"; to: 1.0; duration: 500; easing.type: Easing.OutCubic }
                        NumberAnimation { target: freshCartridgeNode; property: "position.z"; to: 13; duration: 500; easing.type: Easing.OutCubic }

                        // Stabilize weapon posture for chambering
                        NumberAnimation { target: shotgunHolder; property: "position.y"; to: -17; duration: 500; easing.type: Easing.InOutQuad }
                    }
                    // Commit ammo at exact moment Phase 3 completes!
                    ScriptAction {
                        script: {
                            freshCartridgeNode.visible = false;
                            shotgunWeapon.commitReload();
                        }
                    }

                    // Phase 4 — Snap Barrel Shut & Ready (1.15s – 1.60s = 450 ms)
                    ParallelAnimation {
                        // Snap barrel sub-mesh sharply back up to 0° (Easing.OutBack)
                        NumberAnimation { target: shotgunBarrelAssembly; property: "eulerRotation.x"; to: 0; duration: 260; easing.type: Easing.OutBack }

                        // Upward flick of shotgun body and return cleanly to ready stance
                        SequentialAnimation {
                            ParallelAnimation {
                                NumberAnimation { target: shotgunHolder; property: "position.y"; to: -11; duration: 140; easing.type: Easing.OutQuad }
                                NumberAnimation { target: shotgunHolder; property: "eulerRotation.x"; to: -6; duration: 140; easing.type: Easing.OutQuad }
                            }
                            ParallelAnimation {
                                NumberAnimation { target: shotgunHolder; property: "position.y"; to: -14; duration: 310; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shotgunHolder; property: "position.z"; to: -36; duration: 310; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shotgunHolder; property: "position.x"; to: 18; duration: 310; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shotgunHolder; property: "eulerRotation.x"; to: 0; duration: 310; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shotgunHolder; property: "eulerRotation.y"; to: 180; duration: 310; easing.type: Easing.OutCubic }
                                NumberAnimation { target: shotgunHolder; property: "eulerRotation.z"; to: 0; duration: 310; easing.type: Easing.OutCubic }
                            }
                        }
                    }
                }

                // --- SHOTGUN MAIN RECEIVER (Black Parkerized Steel) ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.060, 0.085, 0.32)
                    materials: [ PrincipledMaterial { baseColor: "#1a1d22"; metalness: 0.85; roughness: 0.35 } ]
                }

                // --- TACTICAL PISTOL GRIP & REAR STOCK ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.045, 0.09, 0.22)
                    position: Qt.vector3d(0, -2.5, -24)
                    eulerRotation: Qt.vector3d(-6, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#16181c"; roughness: 0.75 } ]
                }
                // Rubberized Recoil Pad
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.048, 0.098, 0.035)
                    position: Qt.vector3d(0, -3.8, -35)
                    eulerRotation: Qt.vector3d(-6, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#0d0e10"; roughness: 0.9 } ]
                }
                // Ergonomic Combat Grip
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.038, 0.10, 0.055)
                    position: Qt.vector3d(0, -7.0, -8)
                    eulerRotation: Qt.vector3d(-18, 0, 0)
                    materials: [ PrincipledMaterial { baseColor: "#111316"; roughness: 0.85 } ]
                }

                // --- BREECH FACE & CHAMBER WELL ---
                Model {
                    source: "#Cube"
                    scale: Qt.vector3d(0.052, 0.075, 0.02)
                    position: Qt.vector3d(0, 0.8, 14)
                    materials: [ PrincipledMaterial { baseColor: "#22252a"; metalness: 0.9; roughness: 0.3 } ]
                }

                // --- SPENT SHELL (Ejected backwards in Phase 2) ---
                Node {
                    id: spentShellNode
                    position: Qt.vector3d(0, 1.0, 13)
                    eulerRotation: Qt.vector3d(0, 0, 0)
                    visible: false
                    opacity: 1.0

                    // Red Plastic Hull
                    Model {
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.026, 0.065, 0.026)
                        position: Qt.vector3d(0, 0, 3)
                        eulerRotation: Qt.vector3d(90, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#a93226"; roughness: 0.5 } ]
                    }
                    // Brass Rim Base
                    Model {
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.028, 0.022, 0.028)
                        position: Qt.vector3d(0, 0, -1)
                        eulerRotation: Qt.vector3d(90, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#b7950b"; metalness: 0.85; roughness: 0.35 } ]
                    }
                }

                // --- FRESH CARTRIDGE (Loaded forward into chamber in Phase 3) ---
                Node {
                    id: freshCartridgeNode
                    position: Qt.vector3d(2, 8, -6)
                    eulerRotation: Qt.vector3d(-38, 0, 0)
                    visible: false
                    opacity: 1.0

                    // Gleaming Red Shell Hull
                    Model {
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.026, 0.065, 0.026)
                        position: Qt.vector3d(0, 0, 3)
                        eulerRotation: Qt.vector3d(90, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#e74c3c"; roughness: 0.35 } ]
                    }
                    // Golden Brass Base
                    Model {
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.028, 0.022, 0.028)
                        position: Qt.vector3d(0, 0, -1)
                        eulerRotation: Qt.vector3d(90, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#ffd700"; metalness: 0.92; roughness: 0.2 } ]
                    }
                }

                // --- BREAK-ACTION HINGED BARREL ASSEMBLY (Hinges downward around pivot at 0, 0.5, 13) ---
                Node {
                    id: shotgunBarrelAssembly
                    position: Qt.vector3d(0, 0.5, 13)
                    eulerRotation: Qt.vector3d(0, 0, 0)

                    // Heavy Smoothbore Barrel
                    Model {
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.045, 0.36, 0.045)
                        position: Qt.vector3d(0, 1.3, 17)
                        eulerRotation: Qt.vector3d(90, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#121417"; metalness: 0.9; roughness: 0.25 } ]
                    }
                    // Tubular Magazine Underbarrel
                    Model {
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.038, 0.32, 0.038)
                        position: Qt.vector3d(0, -2.7, 15)
                        eulerRotation: Qt.vector3d(90, 0, 0)
                        materials: [ PrincipledMaterial { baseColor: "#1d2126"; metalness: 0.8; roughness: 0.4 } ]
                    }
                    // Ribbed Polymer Pump / Forend
                    Model {
                        source: "#Cube"
                        scale: Qt.vector3d(0.065, 0.075, 0.18)
                        position: Qt.vector3d(0, -2.7, 9)
                        materials: [ PrincipledMaterial { baseColor: "#22272e"; roughness: 0.8 } ]
                    }

                    // Tactical Bead Front Sight
                    Model {
                        source: "#Cube"
                        scale: Qt.vector3d(0.015, 0.025, 0.02)
                        position: Qt.vector3d(0, 4.5, 33)
                        materials: [ PrincipledMaterial { baseColor: "#ff5722"; lighting: PrincipledMaterial.NoLighting } ]
                    }

                    // Shotgun Muzzle Flash & Light
                    Model {
                        id: shotgunMuzzleFlash
                        source: "#Cube"
                        scale: Qt.vector3d(0.20, 0.20, 0.20)
                        position: Qt.vector3d(0, 1.3, 39)
                        visible: false
                        materials: [ PrincipledMaterial { baseColor: "#ff5722"; lighting: PrincipledMaterial.NoLighting } ]
                    }
                    PointLight {
                        id: shotgunFlashLight
                        position: Qt.vector3d(0, 1.3, 39)
                        color: "#ff5722"
                        brightness: 12.0
                        visible: shotgunMuzzleFlash.visible
                    }
                }
            }
        }

        // Lighting: Industrial facility corridor illumination
        DirectionalLight {
            eulerRotation: Qt.vector3d(-55, 30, 0)
            brightness: (levelManager && levelManager.currentLevel === 3) ? 3.5 : 2.4
            ambientColor: (levelManager && levelManager.currentLevel === 3) ? "#5a6878" : "#424a59"
        }

        PointLight {
            position: (levelManager && levelManager.currentLevel === 3) ? Qt.vector3d(2000, 300, 2000) : Qt.vector3d(800, 240, 800)
            brightness: (levelManager && levelManager.currentLevel === 3) ? 7.5 : 6.0
            color: (levelManager && levelManager.currentLevel === 3) ? "#f5e6cb" : "#d8e6f8"
        }

        // ==================== DYNAMIC TILE-TO-BLOCK LEVEL RENDERER ====================
        LevelView {
            id: levelView
            levelManager: levelManager
            puzzleManager: puzzleManager
            bossArena: bossArena
            animationManager: animationManager
            cameraYaw: root.frameCameraYaw
            gasLeakActive: root.gasLeakActive
            gasLeakSector: root.gasLeakSector
            player: player
        }

        // ==================== 3D BULLET TRACERS (Stage V8) ====================
        Repeater3D {
            model: 8
            Node {
                readonly property var tracerItem: (index < animationManager.tracers.length) ? animationManager.tracers[index] : null
                visible: tracerItem !== null && tracerItem.alpha > 0.01
                position: tracerItem ? Qt.vector3d(tracerItem.midX, tracerItem.midY, tracerItem.midZ) : Qt.vector3d(0, -9999, 0)
                eulerRotation: tracerItem ? Qt.vector3d(tracerItem.pitch, tracerItem.yaw, 0) : Qt.vector3d(0, 0, 0)
                Model {
                    source: "#Cube"
                    scale: tracerItem ? Qt.vector3d(0.04, 0.04, tracerItem.length / 100.0) : Qt.vector3d(0, 0, 0)
                    materials: [
                        PrincipledMaterial {
                            baseColor: tracerItem ? tracerItem.color : "#ffffff"
                            lighting: PrincipledMaterial.NoLighting
                            opacity: tracerItem ? tracerItem.alpha : 0.0
                        }
                    ]
                }
            }
        }

        // ==================== 3D HIT SPARKS & BLOCK DEBRIS (Stage V8) ====================
        Repeater3D {
            model: 16
            Model {
                readonly property var sparkItem: (index < animationManager.sparks.length) ? animationManager.sparks[index] : null
                visible: sparkItem !== null && sparkItem.alpha > 0.01
                source: "#Cube"
                position: sparkItem ? Qt.vector3d(sparkItem.x, sparkItem.y, sparkItem.z) : Qt.vector3d(0, -9999, 0)
                scale: sparkItem ? Qt.vector3d(sparkItem.size / 100.0, sparkItem.size / 100.0, sparkItem.size / 100.0) : Qt.vector3d(0, 0, 0)
                materials: [
                    PrincipledMaterial {
                        baseColor: sparkItem ? sparkItem.color : "#ffffff"
                        lighting: PrincipledMaterial.NoLighting
                        opacity: sparkItem ? sparkItem.alpha : 0.0
                    }
                ]
            }
        }

        // ==================== 3D VENT EXPLOSION DEBRIS (Stage V8) ====================
        Repeater3D {
            model: 16
            Model {
                readonly property var debrisItem: (index < animationManager.ventBursts.length) ? animationManager.ventBursts[index] : null
                visible: debrisItem !== null && debrisItem.alpha > 0.01
                source: "#Cube"
                position: debrisItem ? Qt.vector3d(debrisItem.x, debrisItem.y, debrisItem.z) : Qt.vector3d(0, -9999, 0)
                scale: debrisItem ? Qt.vector3d(debrisItem.size / 100.0, debrisItem.size / 100.0, debrisItem.size / 100.0) : Qt.vector3d(0, 0, 0)
                materials: [
                    PrincipledMaterial {
                        baseColor: debrisItem ? debrisItem.color : "#ffffff"
                        lighting: PrincipledMaterial.NoLighting
                        opacity: debrisItem ? debrisItem.alpha : 0.0
                    }
                ]
            }
        }

        // ==================== 3D MULTIPLAYER REMOTE SURVIVORS ====================
        Repeater3D {
            model: (networkManager && networkManager.isMultiplayer) ? networkManager.remotePlayers : []

            SurvivorModel {
                playerId: modelData.id
                playerName: modelData.name
                playerColor: modelData.colorHex
                position: Qt.vector3d(modelData.x, modelData.y, modelData.z)
                yaw: modelData.yaw
                pitch: modelData.pitch
                isMoving: modelData.isMoving
                isShooting: modelData.isShooting
                isCrouching: modelData.isCrouching
                isDead: modelData.isDead
                isDowned: modelData.isDowned
                health: modelData.health
                currentWeaponIndex: modelData.weaponIndex
            }
        }

        // ==================== 3D VOXEL ENEMIES (Rendered from pool via Repeater) ====================
        Repeater3D {
            model: enemyManager.poolSize()

            EnemyModel {
                enemyObj: enemyManager.enemyAt(index)
                cameraYaw: root.frameCameraYaw
            }
        }

        // ==================== 3D VOXEL PICKUP TEXTURES & MODELS ====================
        Texture {
            id: texFoodPack
            source: "../assets/textures/food_pack.png"
            magFilter: Texture.Linear
            minFilter: Texture.Linear
            generateMipmaps: true
        }
        Texture {
            id: texBandage
            source: "../assets/textures/bandage.png"
            magFilter: Texture.Linear
            minFilter: Texture.Linear
            generateMipmaps: true
        }
        Texture {
            id: texMedkit
            source: "../assets/textures/medkit.png"
            magFilter: Texture.Linear
            minFilter: Texture.Linear
            generateMipmaps: true
        }

        // Food Pack
        Node {
            position: pickupFood.renderPosition
            eulerRotation: Qt.vector3d(0, pickupFood.rotationY, 0)
            visible: !pickupFood.isCollected
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.40, 0.22, 0.30)
                materials: [ PrincipledMaterial { baseColorMap: texFoodPack; roughness: 0.50; metalness: 0.25 } ]
            }
        }
        // Bandage
        Node {
            position: pickupBandage.renderPosition
            eulerRotation: Qt.vector3d(0, pickupBandage.rotationY, 0)
            visible: !pickupBandage.isCollected
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.32, 0.28, 0.22)
                materials: [ PrincipledMaterial { baseColorMap: texBandage; roughness: 0.55; metalness: 0.20 } ]
            }
        }
        // Medkit
        Node {
            position: pickupMedkit.renderPosition
            eulerRotation: Qt.vector3d(0, pickupMedkit.rotationY, 0)
            visible: !pickupMedkit.isCollected
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.45, 0.32, 0.35)
                materials: [ PrincipledMaterial { baseColorMap: texMedkit; roughness: 0.40; metalness: 0.50 } ]
            }
        }
        // Extra Bandage (Loading Bay)
        Node {
            position: pickupExtraBandage.renderPosition
            eulerRotation: Qt.vector3d(0, pickupExtraBandage.rotationY, 0)
            visible: !pickupExtraBandage.isCollected
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.32, 0.28, 0.22)
                materials: [ PrincipledMaterial { baseColorMap: texBandage; roughness: 0.55; metalness: 0.20 } ]
            }
        }
        // Extra Food Pack (Pre-Elevator)
        Node {
            position: pickupExtraFood.renderPosition
            eulerRotation: Qt.vector3d(0, pickupExtraFood.rotationY, 0)
            visible: !pickupExtraFood.isCollected
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.40, 0.22, 0.30)
                materials: [ PrincipledMaterial { baseColorMap: texFoodPack; roughness: 0.50; metalness: 0.25 } ]
            }
        }
        // Extra Medkit
        Node {
            position: pickupExtraMedkit.renderPosition
            eulerRotation: Qt.vector3d(0, pickupExtraMedkit.rotationY, 0)
            visible: !pickupExtraMedkit.isCollected
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.45, 0.32, 0.35)
                materials: [ PrincipledMaterial { baseColorMap: texMedkit; roughness: 0.40; metalness: 0.50 } ]
            }
        }

        // ==================== LEVEL 1 EXTRA 3D VOXEL PICKUPS ====================
        Repeater3D {
            model: root.l1ExtraPickups
            delegate: Node {
                position: modelData.renderPosition
                eulerRotation: Qt.vector3d(0, modelData.rotationY, 0)
                visible: levelManager.currentLevel === 1 && !modelData.isCollected

                Model {
                    source: "#Cube"
                    scale: (modelData.itemType === Inventory.Medkit)
                           ? Qt.vector3d(0.45, 0.32, 0.35)
                           : ((modelData.itemType === Inventory.FoodPack) ? Qt.vector3d(0.40, 0.22, 0.30) : Qt.vector3d(0.32, 0.28, 0.22))
                    materials: [ PrincipledMaterial {
                        baseColorMap: (modelData.itemType === Inventory.Medkit)
                                      ? texMedkit
                                      : ((modelData.itemType === Inventory.FoodPack) ? texFoodPack : texBandage)
                        roughness: (modelData.itemType === Inventory.Medkit) ? 0.40 : 0.50
                        metalness: (modelData.itemType === Inventory.Medkit) ? 0.50 : 0.25
                    } ]
                }
            }
        }

        // ==================== LEVEL 3 SPAWN ROOM 3D VOXEL PICKUPS ====================
        Repeater3D {
            model: root.l3SpawnPickups
            delegate: Node {
                position: modelData.renderPosition
                eulerRotation: Qt.vector3d(0, modelData.rotationY, 0)
                visible: levelManager.currentLevel === 3 && !modelData.isCollected

                Model {
                    source: "#Cube"
                    scale: (modelData.itemType === Inventory.Medkit)
                           ? Qt.vector3d(0.45, 0.32, 0.35)
                           : ((modelData.itemType === Inventory.FoodPack) ? Qt.vector3d(0.40, 0.22, 0.30) : Qt.vector3d(0.32, 0.28, 0.22))
                    materials: [ PrincipledMaterial {
                        baseColorMap: (modelData.itemType === Inventory.Medkit)
                                      ? texMedkit
                                      : ((modelData.itemType === Inventory.FoodPack) ? texFoodPack : texBandage)
                        roughness: (modelData.itemType === Inventory.Medkit) ? 0.40 : 0.50
                        metalness: (modelData.itemType === Inventory.Medkit) ? 0.50 : 0.25
                    } ]
                }
            }
        }
    }

    // ==================== INPUT HANDLING & CONTROLS ====================
    Item {
        id: inputHandler
        anchors.fill: parent
        focus: true

        property bool moveForward: false
        property bool moveBackward: false
        property bool moveLeft: false
        property bool moveRight: false
        property bool eKeyHeld: false

        function syncMovement() {
            if (root.playerIsDowned || player.isDead || root.showingLevelBriefing) {
                player.setMoveInput(false, false, false, false)
                return
            }
            player.setMoveInput(moveForward, moveBackward, moveLeft, moveRight)
        }

        Keys.onPressed: function(event) {
            if (root.showingLevelBriefing) {
                if (event.key === Qt.Key_Escape) {
                    levelBriefingOverlay.skipBriefing()
                } else if (event.key === Qt.Key_Left) {
                    levelBriefingOverlay.previousSlide()
                } else if (event.key === Qt.Key_Space ||
                           event.key === Qt.Key_Return ||
                           event.key === Qt.Key_Enter ||
                           event.key === Qt.Key_Right) {
                    levelBriefingOverlay.nextSlide()
                }
                event.accepted = true
                return
            }

            if (event.key === Qt.Key_Escape) {
                if (puzzleManager.activePuzzle > 0) {
                    puzzleManager.closeActivePuzzle()
                    root.mouseLookActive = true
                    event.accepted = true
                    return
                }
                if (gameManager.isPlaying) {
                    gameManager.pauseGame()
                } else if (gameManager.isPaused) {
                    gameManager.resumeGame()
                    root.mouseLookActive = true
                }
                event.accepted = true
                return
            }

            // Prologue / Intro Slideshow key handling
            if (root.showingPrologue) {
                if (event.key === Qt.Key_Escape) {
                    introSlideshow.skipIntro()
                } else if (event.key === Qt.Key_Left || event.key === Qt.Key_A) {
                    introSlideshow.previousSlide()
                } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space || event.key === Qt.Key_Right || event.key === Qt.Key_D) {
                    introSlideshow.nextSlide()
                }
                event.accepted = true
                return
            }

            // Story screen key handling
            if (gameManager.isStoryText) {
                if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
                    storyScreen.continueRequested()
                }
                event.accepted = true
                return
            }

            if (!gameManager.isPlaying) return

            if (root.playerIsDowned || player.isDead) {
                event.accepted = true
                return
            }

            if (levelManager.keypadVisible) {
                if (event.key === Qt.Key_Escape) {
                    levelManager.closeExitKeypad()
                    root.mouseLookActive = true
                }
                event.accepted = true
                return
            }

            if (event.key === Qt.Key_W) { moveForward = true; syncMovement() }
            else if (event.key === Qt.Key_S) { moveBackward = true; syncMovement() }
            else if (event.key === Qt.Key_A) { moveLeft = true; syncMovement() }
            else if (event.key === Qt.Key_D) { moveRight = true; syncMovement() }
            else if (event.key === Qt.Key_Space) player.jump()
            else if (event.key === Qt.Key_Shift) player.setSprint(true)
            else if (event.key === Qt.Key_Control) player.setCrouch(true)
            else if (event.key === Qt.Key_C) player.setCrawl(true)
            else if (event.key === Qt.Key_Q) { root.cancelAllWeaponReloads(); player.switchWeapon(); }
            else if (event.key === Qt.Key_R) {
                if (!root.activeWeapon.isReloading && root.activeWeapon.ammo < root.activeWeapon.maxAmmo && root.activeWeapon.reserveAmmo > 0) {
                    if (root.activeWeapon.isAiming) root.activeWeapon.toggleAim()
                    root.activeWeapon.reload()
                }
            }
            else if (event.key === Qt.Key_1) player.useFoodPack()
            else if (event.key === Qt.Key_2) player.useBandage()
            else if (event.key === Qt.Key_3) player.useMedkit()
            else if (event.key === Qt.Key_4 && player.hasShotgun) { root.cancelAllWeaponReloads(); player.setCurrentWeaponIndex(2); }
            else if (event.key === Qt.Key_E) {
                if (!event.isAutoRepeat && !eKeyHeld) {
                    eKeyHeld = true
                    if (levelManager.gasLeakActive) {
                        var gPos = levelManager.gasStationPosition
                        var distG = Math.hypot(player.position.x - gPos.x, player.position.z - gPos.z)
                        if (distG < 250.0) {
                            levelManager.interactGasStation(player.position)
                            event.accepted = true
                            return
                        }
                    }
                    if (puzzleManager.activePuzzle > 0) {
                        puzzleManager.closeActivePuzzle()
                        root.mouseLookActive = true
                    } else if (puzzleManager.targetPuzzleId > 0) {
                        if (puzzleManager.interact(player.position, levelManager.currentLevel, !player.isDead && !root.playerIsDowned)) {
                            root.mouseLookActive = false
                            moveForward = false
                            moveBackward = false
                            moveLeft = false
                            moveRight = false
                            syncMovement()
                        }
                    } else {
                        var tgtDoor = levelManager.targetDoor
                        var opened = levelManager.interactWithTargetDoor(player.position, enemyManager, !player.isDead && !root.playerIsDowned)
                        if (opened && tgtDoor && networkManager && networkManager.isMultiplayer) {
                            var wantOpen = (tgtDoor.isOpen || tgtDoor.isOpening)
                            for (var di = 0; di < levelManager.doorCount(); ++di) {
                                if (levelManager.doorAt(di) === tgtDoor) {
                                    console.log((networkManager.isHost ? "[MP-HOST]" : "[MP-CLIENT]"), "Door toggled di=" + di + " wantOpen=" + wantOpen)
                                    networkManager.sendDoorToggle(di, wantOpen)
                                    networkManager.sendWorldEvent("door", di, wantOpen ? 1 : 0)
                                    break
                                }
                            }
                        }
                    }
                }
            }
            else if (event.key === Qt.Key_F) {
                root.flashlightActive = !root.flashlightActive
                root.hitNotificationText = root.flashlightActive ? "TACTICAL FLASHLIGHT: [ENGAGED]" : "TACTICAL FLASHLIGHT: [DISABLED]"
                root.hitNotificationColor = root.flashlightActive ? "#00e5ff" : "#95a5a6"
                hitNotificationTimer.restart()
            }
            else if (event.key === Qt.Key_H) {
                root.hallwayDarknessActive = !root.hallwayDarknessActive
                root.hitNotificationText = root.hallwayDarknessActive ? "DARK HALLWAY SHADER: [ATMOSPHERIC ON]" : "DARK HALLWAY SHADER: [OFF]"
                root.hitNotificationColor = root.hallwayDarknessActive ? "#2ecc71" : "#e67e22"
                hitNotificationTimer.restart()
            }
            else if (event.key === Qt.Key_M) {
                hud.toggleMinimap()
            }
            else if (event.key === Qt.Key_N) {
                hud.toggleNotebook()
            }

            event.accepted = true
        }

        Keys.onReleased: function(event) {
            if (!gameManager.isPlaying || levelManager.keypadVisible) return

            if (event.key === Qt.Key_W) { moveForward = false; syncMovement() }
            else if (event.key === Qt.Key_S) { moveBackward = false; syncMovement() }
            else if (event.key === Qt.Key_A) { moveLeft = false; syncMovement() }
            else if (event.key === Qt.Key_D) { moveRight = false; syncMovement() }
            else if (event.key === Qt.Key_Shift) player.setSprint(false)
            else if (event.key === Qt.Key_Control) player.setCrouch(false)
            else if (event.key === Qt.Key_C) player.setCrawl(false)
            else if (event.key === Qt.Key_E && !event.isAutoRepeat) eKeyHeld = false

            event.accepted = true
        }

        MouseArea {
            id: mouseController
            anchors.fill: parent
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            cursorShape: root.mouseLookActive ? Qt.BlankCursor : Qt.ArrowCursor
            hoverEnabled: true

            property real lastX: 0
            property real lastY: 0
            property bool firstMove: true

            onWheel: function(wheel) {
                if (gameManager.isPlaying && puzzleManager.activePuzzle === 0 && !root.showingLevelBriefing) {
                    root.cancelAllWeaponReloads()
                    player.switchWeapon()
                }
            }

            onPressed: function(mouse) {
                if (root.showingLevelBriefing || !gameManager.isPlaying || puzzleManager.activePuzzle > 0 || levelManager.keypadVisible || root.playerIsDowned || player.isDead) return

                if (!root.mouseLookActive) {
                    root.mouseLookActive = true
                    firstMove = true
                    return
                }

                if (mouse.button === Qt.RightButton) {
                    root.activeWeapon.toggleAim()
                } else if (mouse.button === Qt.LeftButton) {
                    if (root.activeWeapon.isReloading) return
                    var dir = root.playerLookDirection()
                    root.activeWeapon.shootAll(player.cameraPosition, dir, gameWorld, enemyManager, bossArena)
                }
            }

            onPositionChanged: function(mouse) {
                if (root.showingLevelBriefing || !root.mouseLookActive || !gameManager.isPlaying || levelManager.keypadVisible) return

                if (firstMove) {
                    lastX = mouse.x
                    lastY = mouse.y
                    firstMove = false
                    return
                }

                var dx = mouse.x - lastX
                var dy = mouse.y - lastY
                lastX = mouse.x
                lastY = mouse.y

                if (Math.abs(dx) > 0 || Math.abs(dy) > 0) {
                    player.handleMouseMove(dx, dy)
                }

                var edgeMargin = 40
                if (mouse.x < edgeMargin || mouse.x > root.width - edgeMargin ||
                    mouse.y < edgeMargin || mouse.y > root.height - edgeMargin) {
                    player.centerCursor(root)
                    lastX = root.width / 2
                    lastY = root.height / 2
                }
            }
        }
    }

    // ==================== HUD OVERLAY ====================
    HUD {
        id: hud
        anchors.fill: parent
        visible: gameManager.isPlaying && !root.showingLevelBriefing

        playerHealth: player.health
        playerMaxHealth: player.maxHealth
        weaponIndex: player.currentWeaponIndex
        hasHeavyWeapon: player.hasHeavyWeapon
        hasShotgun: player.hasShotgun
        weaponName: (player.currentWeaponIndex === 0) ? "SNIPER RIFLE" : ((player.currentWeaponIndex === 1) ? "PLASMA REPEATER" : "SHOTGUN")
        ammo: root.activeWeapon.ammo
        maxAmmo: root.activeWeapon.maxAmmo
        reserveAmmo: root.activeWeapon.reserveAmmo
        isReloading: root.activeWeapon.isReloading
        reloadProgress: root.activeWeapon.reloadProgress
        isScoped: root.activeWeapon.isAiming
        score: gameManager.score

        sniperAmmo: sniperWeapon.ammo
        sniperReserve: sniperWeapon.reserveAmmo
        heavyAmmo: heavyWeapon.ammo
        heavyReserve: heavyWeapon.reserveAmmo
        shotgunAmmo: shotgunWeapon.ammo
        shotgunReserve: shotgunWeapon.reserveAmmo

        // Nearest enemy info from EnemyManager
        enemyHealth: enemyManager.nearestEnemyHealth
        enemyMaxHealth: enemyManager.nearestEnemyMaxHealth
        enemyDead: enemyManager.nearestEnemyDead
        enemyState: enemyManager.nearestEnemyState
        enemyType: enemyManager.nearestEnemyType
        activeEnemyCount: enemyManager.activeCount

        isLevel3: levelManager.currentLevel === 3
        activeVents: bossArena.activeVentsCount
        totalVents: bossArena.totalVents
        totalVentHp: bossArena.totalVentHp
        maxTotalVentHp: bossArena.maxTotalVentHp
        bossArenaRef: bossArena
        collectedKeysCount: levelManager.collectedKeysCount
        totalKeysRequired: levelManager.totalKeysRequired
        collectedKeysMask: levelManager.collectedKeysMask
        bossCompleted: levelManager.bossCompleted
        extractionAvailable: levelManager.extractionAvailable
        objectiveText: (levelManager.currentLevel === 3)
            ? (levelManager.extractionAvailable
                ? "CORE OVERLOADED // OBJECTIVE: Reach the Extraction Tile!"
                : ("THE LOGIC CORE // KEYS: " + levelManager.collectedKeysCount + "/4 | VENTS: " + bossArena.activeVentsCount + "/4 remaining"))
            : (levelManager.collectedKeysCount >= levelManager.totalKeysRequired
                ? (levelManager.currentLevelName + " // OBJECTIVE: All keys collected — Reach the extraction tile!")
                : (levelManager.currentLevelName + " // OBJECTIVE: Collect Access Keys (" + levelManager.collectedKeysCount + "/4)"))
        hitFeedbackText: root.hitNotificationText
        hitFeedbackColor: root.hitNotificationColor
        foodPacks: player.inventory ? player.inventory.foodPacks : 0
        bandages: player.inventory ? player.inventory.bandages : 0
        medkits: player.inventory ? player.inventory.medkits : 0

        levelName: levelManager.currentLevelName
        difficultyName: gameManager.difficultyName
        fps: root.currentFps
        damageFlashIntensity: animationManager.damageFlash
        healFlashIntensity: animationManager.healFlash
        flashlightActive: root.flashlightActive
        hallwayDarknessActive: root.hallwayDarknessActive
        interactionPrompt: {
            if (root.playerIsDowned) {
                return "DOWNED! BLEEDING OUT (" + Math.ceil(root.bleedoutTimer) + "s) — AWAITING REVIVE"
            }
            if (player.isDead && networkManager && networkManager.isMultiplayer) {
                return "SPECTATING SQUADMATE — RESPAWN AT NEXT EXTRACTION"
            }
            if (root.nearbyDownedTeammateId > 0) {
                return "[E] HOLD TO REVIVE SQUADMATE (" + Math.max(0, 3.0 - root.reviveProgress).toFixed(1) + "s)"
            }
            if (root.elevatorPromptText.length > 0) {
                return root.elevatorPromptText
            }
            if (levelManager && levelManager.gasLeakActive) {
                var gPos = levelManager.gasStationPosition
                if (Math.hypot(player.position.x - gPos.x, player.position.z - gPos.z) < 250.0) {
                    var st = levelManager.gasLeakRepairStage
                    if (st === 0) return "[E] SHUT OFF MAIN ISOLATION VALVE (1/3)"
                    if (st === 1) return "[E] PURGE GAS CONDUITS (2/3)"
                    return "[E] ENGAGE SCRUBBERS & SEAL HATCH (3/3)"
                }
            }
            return (puzzleManager.interactionPrompt.length > 0) ? puzzleManager.interactionPrompt : levelManager.interactionPrompt
        }

        gasLeakActive: levelManager ? levelManager.gasLeakActive : false
        playerInGasZone: root.playerInGasZone
        gasLeakSectorName: levelManager ? levelManager.gasLeakRoomName : ""
        gasLeakRemainingSeconds: levelManager ? Math.ceil(levelManager.gasLeakTimeRemaining) : 0
        gasLeakRepairStage: levelManager ? levelManager.gasLeakRepairStage : 0

        levelManagerRef: levelManager
        playerRef: player
        puzzleManagerRef: puzzleManager
        enemyManagerRef: enemyManager

        isCrawling: player.isCrawling
        isCrouching: player.isCrouching
        isSprinting: player.isSprinting

        // 20-Minute Campaign Mission Timer bindings
        formattedTime: gameManager.formattedTime
        isTimerWarning: gameManager.isTimerWarning
        isTimerCritical: gameManager.isTimerCritical
        timeRemaining: gameManager.timeRemaining
    }

    Connections {
        target: levelManager
        function onKeypadVisibleChanged() {
            if (levelManager.keypadVisible) {
                root.mouseLookActive = false
                inputHandler.moveForward = false
                inputHandler.moveBackward = false
                inputHandler.moveLeft = false
                inputHandler.moveRight = false
                inputHandler.syncMovement()
            }
        }
    }

    // ==================== LEVEL 1 INTERACTIVE PUZZLE OVERLAYS ====================
    CargoManifestPanel {
        anchors.centerIn: parent
        visible: puzzleManager.activePuzzle === PuzzleManager.PuzzleCrane
        puzzleManager: puzzleManager
        onCloseRequested: {
            puzzleManager.closeActivePuzzle()
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
        z: 100
    }

    CircuitPuzzle {
        anchors.centerIn: parent
        visible: puzzleManager.activePuzzle === PuzzleManager.PuzzlePower
        puzzleManager: puzzleManager
        onCloseRequested: {
            puzzleManager.closeActivePuzzle()
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
        z: 100
    }

    SecurityTerminal {
        anchors.centerIn: parent
        visible: puzzleManager.activePuzzle === PuzzleManager.PuzzleSecurity
        puzzleManager: puzzleManager
        onCloseRequested: {
            puzzleManager.closeActivePuzzle()
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
        z: 100
    }

    CoolantControlPanel {
        anchors.centerIn: parent
        visible: puzzleManager.activePuzzle === PuzzleManager.PuzzleCoolant
        puzzleManager: puzzleManager
        onCloseRequested: {
            puzzleManager.closeActivePuzzle()
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
        z: 100
    }

    AdminClueDialog {
        anchors.centerIn: parent
        visible: puzzleManager.activePuzzle === PuzzleManager.PuzzleAdminClue
        puzzleManager: puzzleManager
        onCloseRequested: {
            puzzleManager.closeActivePuzzle()
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
        z: 100
    }

    // ==================== STORY SCREEN (STAGE V2) ====================
    StoryScreen {
        id: storyScreen
        anchors.fill: parent
        visible: gameManager.isStoryText && !introSlideshow.visible && !root.showingLevelBriefing
        title: levelManager.storyTitle
        storyText: levelManager.storyText
        isWin: levelManager.currentLevel > 3 || gameManager.isWon
        onContinueRequested: {
            if (levelManager.currentLevel > 3 || gameManager.isWon) {
                gameManager.triggerWin()
                root.mouseLookActive = false
            } else {
                gameManager.continueFromStory()
                audioManager.playAmbient(levelManager.currentLevel)
                root.mouseLookActive = true
                mouseController.firstMove = true
                player.centerCursor(root)
                inputHandler.forceActiveFocus()
            }
        }
    }

    // ==================== PRE-LEVEL BRIEFING SLIDESHOW ====================
    LevelBriefingOverlay {
        id: levelBriefingOverlay
        anchors.fill: parent
        visible: root.showingLevelBriefing && !introSlideshow.visible && !gameManager.isMainMenu
        onBriefingFinished: {
            root.showingLevelBriefing = false
            if (gameManager.isStoryText) {
                if (levelManager.currentLevel > 3 || gameManager.isWon) {
                    gameManager.triggerWin()
                    root.mouseLookActive = false
                    return
                }
                gameManager.continueFromStory()
            }
            audioManager.playAmbient(levelManager.currentLevel)
            root.mouseLookActive = true
            mouseController.firstMove = true
            player.centerCursor(root)
            inputHandler.forceActiveFocus()
        }
    }

    // ==================== PROLOGUE INTRO SLIDESHOW ====================
    IntroSlideshow {
        id: introSlideshow
        anchors.fill: parent
        visible: root.showingPrologue
        audioManager: audioManager
        onIntroFinished: {
            root.showingPrologue = false
        }
    }

    // ==================== MENUS & MODALS ====================
    MainMenu {
        id: mainMenu
        anchors.fill: parent
        visible: gameManager.isMainMenu && !root.showingPrologue
        gameManager: gameManager
        onStartGameRequested: {
            root.showingPrologue = false
            root.showingTeamSelect = false
            var lvl = mainMenu.selectedLevel ? mainMenu.selectedLevel : 1
            root.startNewCampaign(lvl)
        }
        onStartLevelRequested: function(lvl) {
            root.showingPrologue = false
            root.showingTeamSelect = false
            mainMenu.selectedLevel = lvl
            root.startNewCampaign(lvl)
        }
        onStartPrologueRequested: {
            root.showingPrologue = true
            introSlideshow.resetSlideshow()
        }
        onStartMultiplayerRequested: {
            root.showingPrologue = false
            multiplayerLobby.currentView = "lobby_menu"
            root.showingTeamSelect = true
        }
        onExitRequested: {
            Qt.quit()
        }
    }

    // ==================== MULTIPLAYER TEAM & LOBBY SYSTEM ====================
    MultiplayerLobby {
        id: multiplayerLobby
        anchors.fill: parent
        visible: root.showingTeamSelect || (networkManager && networkManager.inLobby && !networkManager.gameStarted)
        networkManager: networkManager
        gameManager: gameManager
        levelManager: levelManager
        onSinglePlayerRequested: {
            root.showingTeamSelect = false
            if (networkManager) {
                networkManager.leaveLobby()
            }
            inputHandler.forceActiveFocus()
        }
        onMultiplayerGameStarted: function(levelIndex) {
            root.showingTeamSelect = false
            var pCount = networkManager ? networkManager.playerCount : 2
            levelManager.playerCount = pCount
            root.startNewCampaign(levelIndex)
            var slot = networkManager ? networkManager.localPlayerId : 1
            var offsetX = ((slot - 1) % 2 === 1) ? 60.0 : -60.0
            var offsetZ = (slot > 2) ? 60.0 : 0.0
            if (slot > 1) {
                player.position = Qt.vector3d(player.position.x + offsetX, player.position.y, player.position.z + offsetZ)
                player.setPosition(player.position)
            }
            root.hitNotificationText = "FIRETEAM DEPLOYED // SQUAD: " + pCount + " SURVIVORS"
            root.hitNotificationColor = "#2ecc71"
            hitNotificationTimer.restart()
            if (root.showingLevelBriefing) {
                root.mouseLookActive = false
                levelBriefingOverlay.forceActiveFocus()
            } else {
                inputHandler.forceActiveFocus()
            }
        }
        onCloseRequested: {
            root.showingTeamSelect = false
            inputHandler.forceActiveFocus()
        }
    }

    PauseMenu {
        id: pauseMenu
        anchors.fill: parent
        visible: gameManager.isPaused && !root.showingLevelBriefing
        gameManager: gameManager
        currentLevel: levelManager.currentLevel
        onResumeRequested: {
            gameManager.resumeGame()
            audioManager.playAmbient(levelManager.currentLevel)
            root.mouseLookActive = true
            inputHandler.forceActiveFocus()
        }
        onRestartRequested: {
            root.restartCurrentLevel()
            if (!root.showingLevelBriefing) {
                audioManager.playAmbient(levelManager.currentLevel)
                root.mouseLookActive = true
                inputHandler.forceActiveFocus()
            }
        }
        onChangeLevelRequested: function(lvl) {
            root.setupLevel(lvl, false)
            gameManager.restartCurrentLevel()
            if (root.showingLevelBriefing) {
                root.mouseLookActive = false
                levelBriefingOverlay.forceActiveFocus()
            } else {
                audioManager.playAmbient(lvl)
                root.mouseLookActive = true
                inputHandler.forceActiveFocus()
            }
        }
        onMainMenuRequested: {
            root.showingLevelBriefing = false
            audioManager.stopAmbient()
            enemyManager.clearAll()
            gameManager.returnToMainMenu()
            root.mouseLookActive = false
        }
    }

    GameOver {
        id: gameOver
        anchors.fill: parent
        visible: gameManager.isGameOver || (gameManager.isWon && !gameManager.isStoryText)
        isWon: gameManager.isWon
        finalScore: gameManager.score
        failureReason: gameManager.gameOverReason
        isTimeExpired: gameManager.isTimeExpired
        timeRemaining: gameManager.formattedTime
        onRestartRequested: {
            if (gameManager.isWon || gameManager.isTimeExpired) {
                root.startNewCampaign(1)
            } else {
                root.restartCurrentLevel()
                if (!root.showingLevelBriefing) {
                    audioManager.playAmbient(levelManager.currentLevel)
                    root.mouseLookActive = true
                    inputHandler.forceActiveFocus()
                }
            }
        }
        onMainMenuRequested: {
            root.showingLevelBriefing = false
            audioManager.stopAmbient()
            enemyManager.clearAll()
            gameManager.returnToMainMenu()
            root.mouseLookActive = false
        }
    }
}
