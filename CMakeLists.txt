cmake_minimum_required(VERSION 3.22)

project(FPSLabGame LANGUAGES CXX)

set(CMAKE_CXX_STANDARD 17)
set(CMAKE_CXX_STANDARD_REQUIRED ON)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# Find Qt 6 packages required
find_package(Qt6 REQUIRED COMPONENTS Quick Quick3D Multimedia Network)

qt_policy(SET QTP0001 NEW)
qt_policy(SET QTP0004 NEW)

qt_standard_project_setup()

qt_add_executable(FPSLabGame
    main.cpp
)

qt_add_qml_module(FPSLabGame
    URI FPSLabGame
    VERSION 1.0
    QML_FILES
        qml/Main.qml
        qml/HUD.qml
        qml/MainMenu.qml
        qml/PauseMenu.qml
        qml/GameOver.qml
        qml/StoryScreen.qml
        qml/LevelView.qml
        qml/EnemyModel.qml
        qml/VentModel.qml
        qml/DoorModel.qml
        qml/AccessKeyModel.qml
        qml/CraneControlPanel.qml
        qml/CargoManifestPanel.qml
        qml/CircuitPuzzle.qml
        qml/SecurityTerminal.qml
        qml/CoolantControlPanel.qml
        qml/AdminClueDialog.qml
        qml/Minimap.qml
        qml/IntroSlideshow.qml
        qml/LevelBriefingOverlay.qml
        qml/SurvivorModel.qml
        qml/MultiplayerLobby.qml
    RESOURCES
        vg_intro/vg1.png
        vg_intro/vg2.png
        vg_intro/vg3.png
        vg_intro/vg4.png
        vg_intro/vg5.png
        vg_intro/vg1.jpg
        vg_intro/vg2.jpg
        vg_intro/vg3.jpg
        vg_intro/vg4.jpg
        vg_intro/vg5.jpg
        qml/dark_hallway.frag
        qml/dark_hallway.vert
        qml/dark_surface.frag
        assets/textures/stone.png
        assets/textures/stone_wall.png
        assets/textures/stone_wall_alt.png
        assets/textures/door.png
        assets/textures/steel_wall.png
        assets/textures/crate.png
        assets/textures/floor_plate.png
        assets/textures/floor_deck.png
        assets/textures/floor_hallway.png
        assets/textures/exit_elevator.png
        assets/textures/ammo_box.png
        assets/textures/core_wall.png
        assets/textures/container_red.png
        assets/textures/container_blue.png
        assets/textures/container_orange.png
        assets/textures/container_green.png
        assets/textures/wire_puzzle_bg.png
        assets/textures/food_pack.png
        assets/textures/bandage.png
        assets/textures/medkit.png
        assets/textures/sentinel_head.png
        assets/textures/sentinel_armor.png
        assets/textures/sentinel_core.png
        assets/textures/sentinel_gun.png
        assets/textures/drone_panel.png
        assets/textures/survivor.png
        assets/textures/survivor_face.png
        assets/textures/survivor_jacket.png
        assets/textures/survivor_pants.png
        assets/sounds/gunshot.wav
        assets/sounds/plasma_shot.wav
        assets/sounds/reload.wav
        assets/sounds/door.wav
        assets/sounds/enemy_hit.wav
        assets/sounds/death.wav
        assets/sounds/pickup.wav
        assets/sounds/vent_explode.wav
        assets/sounds/level_clear.wav
        assets/sounds/factory_hum.wav
        assets/sounds/armory_hum.wav
        assets/sounds/core_hum.wav
        assets/sounds/prologue_click.wav
        assets/sounds/prologue_alarm.wav
        assets/sounds/prologue_tick.wav
        assets/sounds/prologue_impact.wav
        "assets/level_intro/level 1/1.png"
        "assets/level_intro/level 1/2.png"
        "assets/level_intro/level 1/3.png"
        "assets/level_intro/level 1/4.png"
        "assets/level_intro/level 2.png"
        "assets/level_intro/level 3.png"
        assets/CREDITS.txt
    SOURCES
        src/GameConfig.h
        src/GameManager.h
        src/GameManager.cpp
        src/LevelData.h
        src/LevelData.cpp
        src/LevelManager.h
        src/LevelManager.cpp
        src/TileMapInstancing.h
        src/TileMapInstancing.cpp
        src/Player.h
        src/Player.cpp
        src/GameWorld.h
        src/GameWorld.cpp
        src/Weapon.h
        src/Weapon.cpp
        src/Sniper.h
        src/Sniper.cpp
        src/HeavyWeapon.h
        src/HeavyWeapon.cpp
        src/Shotgun.h
        src/Shotgun.cpp
        src/Enemy.h
        src/Enemy.cpp
        src/EnemyManager.h
        src/EnemyManager.cpp
        src/HealthSystem.h
        src/HealthSystem.cpp
        src/Inventory.h
        src/Inventory.cpp
        src/Pickup.h
        src/Pickup.cpp
        src/AccessKeyPickup.h
        src/AccessKeyPickup.cpp
        src/PuzzleManager.h
        src/PuzzleManager.cpp
        src/Door.h
        src/Door.cpp
        src/CollisionSystem.h
        src/CollisionSystem.cpp
        src/CoolingVent.h
        src/CoolingVent.cpp
        src/BossArena.h
        src/BossArena.cpp
        src/AudioManager.h
        src/AudioManager.cpp
        src/AnimationManager.h
        src/AnimationManager.cpp
        src/NetworkManager.h
        src/NetworkManager.cpp
)

target_include_directories(FPSLabGame PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}/src
)

target_link_libraries(FPSLabGame PRIVATE
    Qt6::Quick
    Qt6::Quick3D
    Qt6::Multimedia
    Qt6::Network
)

# Ensure sound and texture assets are directly accessible from the executable directory
file(COPY ${CMAKE_CURRENT_SOURCE_DIR}/assets DESTINATION ${CMAKE_CURRENT_BINARY_DIR})
add_custom_command(TARGET FPSLabGame POST_BUILD
    COMMAND ${CMAKE_COMMAND} -E copy_directory
        ${CMAKE_CURRENT_SOURCE_DIR}/assets
        $<TARGET_FILE_DIR:FPSLabGame>/assets
)

# Standard target properties for desktop app
set_target_properties(FPSLabGame PROPERTIES
    WIN32_EXECUTABLE ON
    MACOSX_BUNDLE ON
)
