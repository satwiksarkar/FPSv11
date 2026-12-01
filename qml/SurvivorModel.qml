import QtQuick
import QtQuick3D

// =============================================================================
// VANGUARD — Multiplayer Survivor Character Model (Humanoid Rig)
// Realistic near-future civilian facility employee fighting to escape (2039).
// Separate dedicated textures for Head (Face), Torso (Jacket), and Legs (Pants).
// =============================================================================

Node {
    id: root

    // Player Identification & Synchronization Properties
    property int playerId: 1
    property string playerName: "Survivor"
    property color playerColor: "#00A8FF"  // P1 Blue, P2 Orange, P3 Green, P4 Red
    property real yaw: 0.0
    property real pitch: 0.0
    property bool isMoving: false
    property bool isShooting: false
    property bool isCrouching: false
    property bool isDead: false
    property bool isDowned: false
    property int health: 100
    property int currentWeaponIndex: 0     // 0: Sniper Rifle, 1: Heavy Weapon

    // Procedural Animation Phases (Driven by Timer / Network Tick)
    property real walkPhase: 0.0
    property real idlePhase: 0.0

    // Procedural Animation Timer (Runs at ~30 FPS for smooth local animation)
    Timer {
        interval: 33
        running: true
        repeat: true
        onTriggered: {
            if (root.isMoving && !root.isDead) {
                root.walkPhase += 0.32
                if (root.walkPhase > 628.3) root.walkPhase = 0.0
            } else {
                root.idlePhase += 0.05
                if (root.idlePhase > 628.3) root.idlePhase = 0.0
            }
        }
    }

    // Procedural Joint Rotation & Offset Computations
    readonly property real legSwingAngle: root.isDead ? 0.0 : (root.isMoving ? Math.sin(root.walkPhase) * 28.0 : 0.0)
    readonly property real armSwingAngle: root.isDead ? 0.0 : (root.isMoving ? -Math.sin(root.walkPhase) * 14.0 : 0.0)
    readonly property real bobOffset: root.isDead ? 0.0 : (root.isMoving ? Math.abs(Math.sin(root.walkPhase)) * 3.5 : Math.sin(root.idlePhase) * 0.8)
    readonly property real crouchOffset: root.isCrouching ? -38.0 : 0.0

    // ==================== PBR MATERIALS & TEXTURES ====================

    // 1. Dedicated Face Texture (APPLIED ONLY TO HEAD)
    Texture {
        id: texSurvivorFace
        source: "../assets/textures/survivor_face.png"
        magFilter: Texture.Nearest
        minFilter: Texture.Nearest
        generateMipmaps: false
    }

    // 2. Dedicated Utility Jacket Texture (APPLIED TO UPPER TORSO & ARMS)
    Texture {
        id: texSurvivorJacket
        source: "../assets/textures/survivor_jacket.png"
        magFilter: Texture.Nearest
        minFilter: Texture.Nearest
        generateMipmaps: false
    }

    // 3. Dedicated Cargo Pants Texture (APPLIED TO PELVIS & LEGS)
    Texture {
        id: texSurvivorPants
        source: "../assets/textures/survivor_pants.png"
        magFilter: Texture.Nearest
        minFilter: Texture.Nearest
        generateMipmaps: false
    }

    // Face Material (Head Front Plate ONLY)
    PrincipledMaterial {
        id: matSurvivorFace
        baseColorMap: texSurvivorFace
        roughness: 0.65
        metalness: 0.05
    }

    // Utility Jacket Material (Upper Torso Body)
    PrincipledMaterial {
        id: matSurvivorJacket
        baseColorMap: texSurvivorJacket
        roughness: 0.75
        metalness: 0.15
    }

    // Utility Jacket Fabric (Sleeves & Shoulders - Solid charcoal utility fabric, NO chest pockets/zipper)
    PrincipledMaterial {
        id: matJacketFabric
        baseColor: "#30343B"
        roughness: 0.75
        metalness: 0.15
    }

    // Cargo Pants Material (Thighs)
    PrincipledMaterial {
        id: matSurvivorPants
        baseColorMap: texSurvivorPants
        roughness: 0.80
        metalness: 0.10
    }

    // Cargo Trousers Fabric (Pelvis & Shins - Solid dark grey utility cloth)
    PrincipledMaterial {
        id: matPantsFabric
        baseColor: "#484E56"
        roughness: 0.80
        metalness: 0.10
    }

    // Tactical Utility Glove Material
    PrincipledMaterial {
        id: matUtilityGlove
        baseColor: "#282C32"
        roughness: 0.70
        metalness: 0.15
    }

    // Player Variant Identification Band & Badge Material
    PrincipledMaterial {
        id: matPlayerVariant
        baseColor: root.playerColor
        emissiveFactor: Qt.vector3d(0.65, 0.65, 0.65)
        roughness: 0.35
        metalness: 0.45
    }

    // Tactical Skin & Neck Material
    PrincipledMaterial {
        id: matSkin
        baseColor: "#C89D7C"
        roughness: 0.65
        metalness: 0.05
    }

    // Protective Goggles Tinted Glass Material
    PrincipledMaterial {
        id: matGoggles
        baseColor: "#3C5064"
        emissiveFactor: Qt.vector3d(0.2, 0.3, 0.4)
        roughness: 0.15
        metalness: 0.85
    }

    // Weapon Gunmetal Material
    PrincipledMaterial {
        id: matWeapon
        baseColor: "#20242B"
        roughness: 0.35
        metalness: 0.85
    }

    // Utility Dark Equipment Material (Backpack, Pouches)
    PrincipledMaterial {
        id: matUtilityGear
        baseColor: "#22262C"
        roughness: 0.85
        metalness: 0.10
    }

    // Heavy Boots Material
    PrincipledMaterial {
        id: matBoots
        baseColor: "#1B1E22"
        roughness: 0.80
        metalness: 0.20
    }

    // Steel-Toe Cap Material
    PrincipledMaterial {
        id: matSteelToe
        baseColor: "#383E46"
        roughness: 0.30
        metalness: 0.75
    }

    // Dark Hair Material
    PrincipledMaterial {
        id: matHair
        baseColor: "#241E1A"
        roughness: 0.85
    }

    // ==================== CHARACTER RIG & HIERARCHY ====================
    Node {
        id: characterRig
        position: Qt.vector3d(0, root.isDowned ? -25.0 : (root.bobOffset + root.crouchOffset), 0)
        eulerRotation.x: root.isDead ? 85.0 : (root.isDowned ? 80.0 : (root.isCrouching ? 15.0 : 0.0))
        // Body mesh faces +Z while Player forward is (sin(yaw), 0, -cos(yaw));
        // (180 - yaw) aligns character front & rifle barrel with player look/walk direction.
        eulerRotation.y: 180.0 - root.yaw
        Behavior on eulerRotation.x { NumberAnimation { duration: 250 } }

        // ---------- 1. LOWER TORSO / PELVIS (Y = 90..112) ----------
        Node {
            id: pelvisNode
            position: Qt.vector3d(0, 100, 0)

            // Dark Grey Cargo Trousers Pelvis
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.34, 0.18, 0.22)
                materials: [ matPantsFabric ]
            }

            // Tactical Equipment Belt
            Model {
                position: Qt.vector3d(0, 6, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.36, 0.05, 0.24)
                materials: [ PrincipledMaterial { baseColor: "#1B1E23"; roughness: 0.85 } ]
            }
            // Front & Side Utility Pouches
            Model {
                position: Qt.vector3d(14, 4, 11)
                source: "#Cube"
                scale: Qt.vector3d(0.08, 0.08, 0.06)
                materials: [ matUtilityGear ]
            }
            Model {
                position: Qt.vector3d(-14, 4, 11)
                source: "#Cube"
                scale: Qt.vector3d(0.08, 0.08, 0.06)
                materials: [ matUtilityGear ]
            }
        }

        // ---------- 2. UPPER TORSO & JACKET (Y = 112..152) ----------
        Node {
            id: upperTorsoNode
            position: Qt.vector3d(0, 132, 0)

            // Charcoal Utility Jacket Torso (Zipper, Storm Flap, Pockets)
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.42, 0.38, 0.24)
                materials: [ matSurvivorJacket ]
            }

            // Facility Employee Identification Badge (Right Chest)
            Model {
                position: Qt.vector3d(12, 8, 13)
                source: "#Cube"
                scale: Qt.vector3d(0.07, 0.09, 0.02)
                materials: [
                    PrincipledMaterial {
                        baseColor: "#E2E6EA"
                        emissiveFactor: Qt.vector3d(0.25, 0.25, 0.25)
                        roughness: 0.4
                    }
                ]
            }

            // Compact Utility Backpack (Mounted on Back)
            Model {
                position: Qt.vector3d(0, 0, -16)
                source: "#Cube"
                scale: Qt.vector3d(0.28, 0.34, 0.14)
                materials: [ matUtilityGear ]
            }
            // Backpack Accent Straps
            Model {
                position: Qt.vector3d(0, -6, -24)
                source: "#Cube"
                scale: Qt.vector3d(0.22, 0.08, 0.04)
                materials: [ PrincipledMaterial { baseColor: "#16191E"; roughness: 0.9 } ]
            }
        }

        // ---------- 3. HEAD & FACE WITH PITCH (Y = 152..180) ----------
        Node {
            id: headPivot
            position: Qt.vector3d(0, 156, 0)
            // Head pitches up and down to match player's look pitch
            eulerRotation.x: root.isDead ? 0.0 : -root.pitch * 0.65

            // Neck
            Model {
                position: Qt.vector3d(0, -2, 0)
                source: "#Cylinder"
                scale: Qt.vector3d(0.12, 0.08, 0.12)
                materials: [ matSkin ]
            }

            // Head Base (Natural human skin tone on all 6 sides, ears, and neck)
            Model {
                position: Qt.vector3d(0, 10, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.20, 0.22, 0.20)
                materials: [ matSkin ]
            }

            // Natural Human Facial Features strictly on FRONT FACE ONLY (Z = +10.05)
            Model {
                position: Qt.vector3d(0, 10, 10.05)
                source: "#Cube"
                scale: Qt.vector3d(0.198, 0.218, 0.002)
                materials: [ matSurvivorFace ]
            }

            // Practical Short Hair (Top)
            Model {
                position: Qt.vector3d(0, 19, -2)
                source: "#Cube"
                scale: Qt.vector3d(0.21, 0.08, 0.22)
                materials: [ matHair ]
            }

            // Practical Short Hair (Back of Head)
            Model {
                position: Qt.vector3d(0, 10, -6)
                source: "#Cube"
                scale: Qt.vector3d(0.205, 0.20, 0.10)
                materials: [ matHair ]
            }

            // Forehead Protective Goggles
            Model {
                position: Qt.vector3d(0, 16, 11)
                source: "#Cube"
                scale: Qt.vector3d(0.18, 0.05, 0.04)
                materials: [ matGoggles ]
            }
            // Goggle Strap
            Model {
                position: Qt.vector3d(0, 16, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.22, 0.03, 0.21)
                materials: [ PrincipledMaterial { baseColor: "#1B1E23"; roughness: 0.8 } ]
            }
        }

        // ---------- 4. LEFT ARM & WEAPON SUPPORT ----------
        Node {
            id: leftShoulder
            position: Qt.vector3d(-26, 146, 0)
            eulerRotation.x: root.isDead ? 0.0 : (root.isCrouching ? -25.0 : (-root.pitch * 0.4 + root.armSwingAngle - 15.0))
            eulerRotation.y: 20.0

            // Left Shoulder Pad (Jacket fabric)
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.12, 0.12, 0.14)
                materials: [ matJacketFabric ]
            }

            // Left Upper Arm (Jacket sleeve)
            Model {
                position: Qt.vector3d(0, -14, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.10, 0.24, 0.10)
                materials: [ matJacketFabric ]
            }

            // Left Elbow Joint & Forearm
            Node {
                position: Qt.vector3d(0, -26, 0)
                eulerRotation.x: -35.0 // Bent holding weapon forearm

                Model {
                    position: Qt.vector3d(0, -12, 0)
                    source: "#Cube"
                    scale: Qt.vector3d(0.09, 0.22, 0.09)
                    materials: [ matJacketFabric ]
                }

                // Left Hand Utility Glove
                Model {
                    position: Qt.vector3d(0, -24, 0)
                    source: "#Cube"
                    scale: Qt.vector3d(0.08, 0.08, 0.08)
                    materials: [ matUtilityGlove ]
                }

                // Left Wrist Digital Employee Access Band (Cyan Status Glow)
                Model {
                    position: Qt.vector3d(0, -20, 5)
                    source: "#Cube"
                    scale: Qt.vector3d(0.10, 0.03, 0.02)
                    materials: [
                        PrincipledMaterial {
                            baseColor: "#00E5FF"
                            emissiveFactor: Qt.vector3d(0.8, 0.8, 0.8)
                        }
                    ]
                }
            }
        }

        // ---------- 5. RIGHT ARM & WEAPON HOLDER ----------
        Node {
            id: rightShoulder
            position: Qt.vector3d(26, 146, 0)
            eulerRotation.x: root.isDead ? 0.0 : (-root.pitch * 0.8 - 25.0)
            eulerRotation.y: -15.0

            // Right Shoulder Pad (Jacket fabric)
            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.12, 0.12, 0.14)
                materials: [ matJacketFabric ]
            }

            // Player Identification Armband (Color Variant: Blue, Orange, Green, Red)
            Model {
                position: Qt.vector3d(1, -6, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.125, 0.06, 0.125)
                materials: [ matPlayerVariant ]
            }

            // Right Upper Arm (Jacket sleeve)
            Model {
                position: Qt.vector3d(0, -14, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.10, 0.24, 0.10)
                materials: [ matJacketFabric ]
            }

            // Right Elbow & Forearm
            Node {
                position: Qt.vector3d(0, -26, 0)
                eulerRotation.x: -45.0 // Tightly aiming forward

                Model {
                    position: Qt.vector3d(0, -12, 0)
                    source: "#Cube"
                    scale: Qt.vector3d(0.09, 0.22, 0.09)
                    materials: [ matJacketFabric ]
                }

                // Right Hand Utility Glove
                Model {
                    position: Qt.vector3d(0, -24, 0)
                    source: "#Cube"
                    scale: Qt.vector3d(0.08, 0.08, 0.08)
                    materials: [ matUtilityGlove ]
                }

                // ---------- 6. WEAPON ATTACHMENT POINT ----------
                Node {
                    id: weaponMount
                    position: Qt.vector3d(-6, -24, 6)
                    // Shoulder (-25) + Forearm (-45) = -70; +160 yields net +90 deg so +Y barrel aims level forward (+Z)
                    eulerRotation.x: 160.0

                    // Weapon Body
                    Model {
                        source: "#Cube"
                        scale: (root.currentWeaponIndex === 1)
                            ? Qt.vector3d(0.08, 0.55, 0.14)  // Heavy Weapon
                            : ((root.currentWeaponIndex === 2)
                                ? Qt.vector3d(0.09, 0.60, 0.12)  // Shotgun
                                : Qt.vector3d(0.06, 0.75, 0.10)) // Sniper Rifle
                        materials: [ matWeapon ]
                    }
                    // Rifle Barrel
                    Model {
                        position: Qt.vector3d(0, 38, 0)
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.025, 0.25, 0.025)
                        materials: [ matWeapon ]
                    }
                    // Rifle Scope (aligned parallel to barrel, mounted on top)
                    Model {
                        position: Qt.vector3d(0, 5, -8)
                        source: "#Cylinder"
                        scale: Qt.vector3d(0.03, 0.18, 0.03)
                        materials: [ PrincipledMaterial { baseColor: "#111418"; metalness: 0.9; roughness: 0.2 } ]
                    }

                    // Muzzle Flash
                    Model {
                        id: muzzleFlashNode
                        position: Qt.vector3d(0, 52, 0)
                        visible: root.isShooting
                        source: "#Cube"
                        scale: Qt.vector3d(0.12, 0.20, 0.12)
                        materials: [
                            PrincipledMaterial {
                                baseColor: "#FFD700"
                                emissiveFactor: Qt.vector3d(4.0, 3.0, 1.0)
                            }
                        ]
                    }
                }
            }
        }

        // ---------- 7. LEFT LEG & BOOT ----------
        Node {
            id: leftHip
            position: Qt.vector3d(-12, 92, 0)
            eulerRotation.x: root.isDead ? 0.0 : (root.isCrouching ? -40.0 : root.legSwingAngle)

            // Left Thigh (Cargo Trousers)
            Model {
                position: Qt.vector3d(0, -20, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.14, 0.38, 0.15)
                materials: [ matSurvivorPants ]
            }
            // Cargo Pocket
            Model {
                position: Qt.vector3d(-8, -18, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.04, 0.14, 0.10)
                materials: [ matUtilityGear ]
            }

            // Left Knee & Shin
            Node {
                position: Qt.vector3d(0, -40, 0)
                eulerRotation.x: root.isDead ? 0.0 : (root.isCrouching ? 55.0 : Math.max(0.0, -root.legSwingAngle * 0.8))

                // Left Knee Pad
                Model {
                    position: Qt.vector3d(0, 0, 8)
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.10, 0.04)
                    materials: [ PrincipledMaterial { baseColor: "#22262B"; roughness: 0.85 } ]
                }

                // Left Shin (Cargo Trousers)
                Model {
                    position: Qt.vector3d(0, -18, 0)
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.36, 0.12)
                    materials: [ matPantsFabric ]
                }

                // Left Heavy Safety Boot
                Model {
                    position: Qt.vector3d(0, -36, 4)
                    source: "#Cube"
                    scale: Qt.vector3d(0.13, 0.14, 0.22)
                    materials: [ matBoots ]
                }
                // Steel-Toe Cap
                Model {
                    position: Qt.vector3d(0, -38, 12)
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.08, 0.06)
                    materials: [ matSteelToe ]
                }
            }
        }

        // ---------- 8. RIGHT LEG & BOOT ----------
        Node {
            id: rightHip
            position: Qt.vector3d(12, 92, 0)
            eulerRotation.x: root.isDead ? 0.0 : (root.isCrouching ? -40.0 : -root.legSwingAngle)

            // Right Thigh (Cargo Trousers)
            Model {
                position: Qt.vector3d(0, -20, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.14, 0.38, 0.15)
                materials: [ matSurvivorPants ]
            }
            // Cargo Pocket
            Model {
                position: Qt.vector3d(8, -18, 0)
                source: "#Cube"
                scale: Qt.vector3d(0.04, 0.14, 0.10)
                materials: [ matUtilityGear ]
            }

            // Right Knee & Shin
            Node {
                position: Qt.vector3d(0, -40, 0)
                eulerRotation.x: root.isDead ? 0.0 : (root.isCrouching ? 55.0 : Math.max(0.0, root.legSwingAngle * 0.8))

                // Right Knee Pad
                Model {
                    position: Qt.vector3d(0, 0, 8)
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.10, 0.04)
                    materials: [ PrincipledMaterial { baseColor: "#22262B"; roughness: 0.85 } ]
                }

                // Right Shin (Cargo Trousers)
                Model {
                    position: Qt.vector3d(0, -18, 0)
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.36, 0.12)
                    materials: [ matPantsFabric ]
                }

                // Right Heavy Safety Boot
                Model {
                    position: Qt.vector3d(0, -36, 4)
                    source: "#Cube"
                    scale: Qt.vector3d(0.13, 0.14, 0.22)
                    materials: [ matBoots ]
                }
                // Steel-Toe Cap
                Model {
                    position: Qt.vector3d(0, -38, 12)
                    source: "#Cube"
                    scale: Qt.vector3d(0.12, 0.08, 0.06)
                    materials: [ matSteelToe ]
                }
            }
        }
    }

    // ==================== 3D OVERHEAD TEAMMATE TAG ====================
    // Floating tactical identification diamond marker above player head
    Node {
        id: overheadTag
        position: Qt.vector3d(0, 195, 0)
        visible: !root.isDead

        // Standard Squad Member Identification Diamond
        Model {
            visible: !root.isDowned
            source: "#Cube"
            scale: Qt.vector3d(0.06, 0.06, 0.06)
            eulerRotation: Qt.vector3d(45, 45, 0)
            materials: [ matPlayerVariant ]
        }

        // Pulsing Distress Marker when Downed
        Node {
            id: distressTag
            visible: root.isDowned
            property real pulse: 1.0

            SequentialAnimation on pulse {
                loops: Animation.Infinite
                running: root.isDowned
                NumberAnimation { to: 1.5; duration: 400; easing.type: Easing.InOutQuad }
                NumberAnimation { to: 0.9; duration: 400; easing.type: Easing.InOutQuad }
            }

            Model {
                source: "#Cube"
                scale: Qt.vector3d(0.12 * distressTag.pulse, 0.12 * distressTag.pulse, 0.12 * distressTag.pulse)
                eulerRotation: Qt.vector3d(45, 45, 0)
                materials: [
                    PrincipledMaterial {
                        baseColor: "#FFB300"
                        emissiveFactor: Qt.vector3d(2.0, 1.2, 0.0)
                        roughness: 0.2
                    }
                ]
            }
        }
    }
}
