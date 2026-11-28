#include "AudioManager.h"
#include <utility>
#include <algorithm>
#include <memory>
#include <QCoreApplication>
#include <QDir>
#include <QFileInfo>
#include <QFile>
#include <QStandardPaths>
#include <QDebug>

AudioManager::AudioManager(QObject *parent)
    : QObject(parent)
    , m_masterVolume(1.0f)
    , m_soundEnabled(true)
    , m_currentAmbientLevel(0)
    , m_currentAmbient(nullptr)
{
    qDebug() << "[AudioManager] Initializing audio subsystem with preloaded voice pools...";
    preloadAllSounds();
    qDebug() << "[AudioManager] Initialized successfully. Sound enabled:" << m_soundEnabled
             << "Master volume:" << m_masterVolume;
}

AudioManager::~AudioManager()
{
    stopAmbient();
    stopPrologueMusic();
    for (auto &pool : m_soundPools) {
        qDeleteAll(pool);
        pool.clear();
    }
    m_soundPools.clear();
    qDeleteAll(m_ambientTracks);
    m_ambientTracks.clear();
    if (m_prologuePlayer) {
        delete m_prologuePlayer;
        m_prologuePlayer = nullptr;
    }
    if (m_prologueAudioOutput) {
        delete m_prologueAudioOutput;
        m_prologueAudioOutput = nullptr;
    }
}

float AudioManager::masterVolume() const
{
    return m_masterVolume;
}

void AudioManager::setMasterVolume(float volume)
{
    float clamped = std::clamp(volume, 0.0f, 1.0f);
    if (!qFuzzyCompare(m_masterVolume, clamped)) {
        m_masterVolume = clamped;
        for (const auto &pool : std::as_const(m_soundPools)) {
            for (auto *effect : pool) {
                if (effect) {
                    effect->setVolume(m_masterVolume * 0.85f);
                }
            }
        }
        if (m_currentAmbient) {
            m_currentAmbient->setVolume(m_masterVolume * 0.45f);
        }
        if (m_prologueAudioOutput && (!m_prologueFadeTimer || !m_prologueFadeTimer->isActive())) {
            m_prologueAudioOutput->setVolume(m_masterVolume * 0.70f);
        }
        emit masterVolumeChanged(m_masterVolume);
    }
}

bool AudioManager::soundEnabled() const
{
    return m_soundEnabled;
}

void AudioManager::setSoundEnabled(bool enabled)
{
    if (m_soundEnabled != enabled) {
        m_soundEnabled = enabled;
        if (!m_soundEnabled) {
            stopAmbient();
            stopPrologueMusic();
            for (const auto &pool : std::as_const(m_soundPools)) {
                for (auto *effect : pool) {
                    if (effect && effect->isPlaying()) {
                        effect->stop();
                    }
                }
            }
        } else {
            if (m_currentAmbientLevel > 0) {
                playAmbient(m_currentAmbientLevel);
            }
        }
        emit soundEnabledChanged(m_soundEnabled);
    }
}

QString AudioManager::findSoundFile(const QString &fileName)
{
    // Search candidate directories on local disk
    const QStringList searchDirs = {
        QCoreApplication::applicationDirPath() + QStringLiteral("/assets/sounds/"),
        QCoreApplication::applicationDirPath() + QStringLiteral("/../assets/sounds/"),
        QDir::currentPath() + QStringLiteral("/assets/sounds/"),
        QStringLiteral("C:/Users/HP/OneDrive/Desktop/Programming/CG_lab/FPSv11/qt project/assets/sounds/"),
        QStringLiteral("C:/Users/JOYDEEP/Desktop/qt project/assets/sounds/")
    };

    for (const QString &dir : searchDirs) {
        QString candidate = QDir::cleanPath(dir + fileName);
        if (QFileInfo::exists(candidate)) {
            return candidate;
        }
    }

    // Fallback: If not found on disk, extract from compiled Qt resources to temporary cache folder
    QString qrcPath = QStringLiteral(":/qt/qml/FPSLabGame/assets/sounds/") + fileName;
    if (QFile::exists(qrcPath)) {
        QString tempDir = QStandardPaths::writableLocation(QStandardPaths::TempLocation) + QStringLiteral("/FPSLabGame/sounds");
        QDir().mkpath(tempDir);
        QString tempFile = tempDir + QStringLiteral("/") + fileName;
        if (!QFileInfo::exists(tempFile)) {
            QFile::copy(qrcPath, tempFile);
        }
        if (QFileInfo::exists(tempFile)) {
            return tempFile;
        }
    }

    qWarning() << "[AudioManager] Could not locate sound file on disk or resources:" << fileName;
    return QString();
}

QUrl AudioManager::resolveAudioSource(const QString &fileName)
{
    QString localFile = findSoundFile(fileName);
    if (!localFile.isEmpty()) {
        return QUrl::fromLocalFile(localFile);
    }
    return QUrl::fromLocalFile(QCoreApplication::applicationDirPath() + QStringLiteral("/assets/sounds/") + fileName);
}

QSoundEffect* AudioManager::createEffect(const QString &fileName, bool loop, float volume)
{
    auto *effect = new QSoundEffect(this);
    QUrl url = resolveAudioSource(fileName);
    effect->setSource(url);
    effect->setVolume(m_masterVolume * volume);
    effect->setLoopCount(loop ? QSoundEffect::Infinite : 1);

    connect(effect, &QSoundEffect::statusChanged, this, [effect, fileName]() {
        if (effect->status() == QSoundEffect::Error) {
            qWarning() << "[AudioManager] Error loading sound:" << fileName << "from" << effect->source();
        } else if (effect->status() == QSoundEffect::Ready) {
            qDebug() << "[AudioManager] Sound ready:" << fileName;
        }
    });

    return effect;
}

void AudioManager::preloadAllSounds()
{
    struct SoundDef {
        QString name;
        int poolSize;
        float defaultVolume;
    };

    // Preload sound effects with dedicated voice pools
    const QList<SoundDef> effectDefs = {
        { QStringLiteral("gunshot.wav"),      4, 0.90f },
        { QStringLiteral("plasma_shot.wav"),  4, 0.85f },
        { QStringLiteral("enemy_hit.wav"),    4, 0.90f },
        { QStringLiteral("pickup.wav"),       3, 0.80f },
        { QStringLiteral("reload.wav"),       2, 0.75f },
        { QStringLiteral("door.wav"),         2, 0.85f },
        { QStringLiteral("death.wav"),        1, 0.95f },
        { QStringLiteral("vent_explode.wav"), 2, 1.00f },
        { QStringLiteral("level_clear.wav"),  1, 0.95f },
        { QStringLiteral("prologue_click.wav"),  4, 0.65f },
        { QStringLiteral("prologue_alarm.wav"),  2, 0.70f },
        { QStringLiteral("prologue_tick.wav"),   4, 0.50f },
        { QStringLiteral("prologue_impact.wav"), 2, 0.90f }
    };

    for (const auto &def : effectDefs) {
        QVector<QSoundEffect*> pool;
        pool.reserve(def.poolSize);
        for (int i = 0; i < def.poolSize; ++i) {
            pool.append(createEffect(def.name, false, def.defaultVolume));
        }
        m_soundPools.insert(def.name, pool);
        m_poolIndices.insert(def.name, 0);
    }

    // Preload ambient background loops for Level 1, 2, and 3
    m_ambientTracks.insert(1, createEffect(QStringLiteral("factory_hum.wav"), true, 0.40f));
    m_ambientTracks.insert(2, createEffect(QStringLiteral("armory_hum.wav"),  true, 0.40f));
    m_ambientTracks.insert(3, createEffect(QStringLiteral("core_hum.wav"),    true, 0.40f));

    qDebug() << "[AudioManager] Preloaded all sound effect pools and 3 ambient loops.";
}

void AudioManager::playEffectSafe(QSoundEffect *effect, float volumeMultiplier)
{
    if (!effect || !m_soundEnabled) return;

    float vol = std::clamp(m_masterVolume * volumeMultiplier, 0.0f, 1.0f);
    effect->setVolume(vol);

    if (effect->status() == QSoundEffect::Ready) {
        if (effect->isPlaying()) {
            effect->stop();
        }
        effect->play();
    } else if (effect->status() == QSoundEffect::Loading) {
        // Deferred playback: plays as soon as status transitions to Ready
        auto conn = std::make_shared<QMetaObject::Connection>();
        *conn = connect(effect, &QSoundEffect::statusChanged, this, [this, effect, vol, conn]() {
            if (effect->status() == QSoundEffect::Ready) {
                disconnect(*conn);
                if (m_soundEnabled) {
                    effect->setVolume(vol);
                    effect->play();
                }
            } else if (effect->status() == QSoundEffect::Error) {
                disconnect(*conn);
                qWarning() << "[AudioManager] Deferred playback failed, status Error on:" << effect->source();
            }
        });
    } else {
        qWarning() << "[AudioManager] Cannot play effect, status:" << effect->status() << "source:" << effect->source();
    }
}

void AudioManager::playPooledEffect(const QString &soundName, float volumeMultiplier)
{
    if (!m_soundEnabled) return;

    if (!m_soundPools.contains(soundName)) {
        qWarning() << "[AudioManager] Sound not found in pool:" << soundName;
        return;
    }

    const auto &pool = m_soundPools[soundName];
    if (pool.isEmpty()) return;

    int idx = m_poolIndices.value(soundName, 0);
    m_poolIndices[soundName] = (idx + 1) % pool.size();

    QSoundEffect *effect = pool[idx];
    playEffectSafe(effect, volumeMultiplier);
}

void AudioManager::playSound(const QString &soundName)
{
    QString name = soundName;
    if (!name.endsWith(QStringLiteral(".wav"))) {
        name += QStringLiteral(".wav");
    }
    playPooledEffect(name, 0.85f);
}

void AudioManager::playGunshot()
{
    playPooledEffect(QStringLiteral("gunshot.wav"), 0.90f);
}

void AudioManager::playHeavyGunshot()
{
    playPooledEffect(QStringLiteral("plasma_shot.wav"), 0.85f);
}

void AudioManager::playReload()
{
    playPooledEffect(QStringLiteral("reload.wav"), 0.75f);
}

void AudioManager::playDoor()
{
    playPooledEffect(QStringLiteral("door.wav"), 0.85f);
}

void AudioManager::playEnemyHit()
{
    playPooledEffect(QStringLiteral("enemy_hit.wav"), 0.90f);
}

void AudioManager::playDeath()
{
    playPooledEffect(QStringLiteral("death.wav"), 0.95f);
}

void AudioManager::playEnemyGunshot()
{
    playPooledEffect(QStringLiteral("gunshot.wav"), 0.70f);
}

void AudioManager::playPickup()
{
    playPooledEffect(QStringLiteral("pickup.wav"), 0.80f);
}

void AudioManager::playVentExplosion()
{
    playPooledEffect(QStringLiteral("vent_explode.wav"), 1.0f);
}

void AudioManager::playLevelComplete()
{
    playPooledEffect(QStringLiteral("level_clear.wav"), 0.95f);
}

void AudioManager::playAmbient(int level)
{
    if (!m_soundEnabled) return;

    if (level < 1 || level > 3) {
        level = 1;
    }

    if (m_currentAmbientLevel == level && m_currentAmbient && m_currentAmbient->isPlaying()) {
        return; // Already playing the requested ambient loop
    }

    stopAmbient();

    m_currentAmbientLevel = level;
    QSoundEffect *track = m_ambientTracks.value(level, nullptr);
    if (!track) {
        qWarning() << "[AudioManager] Ambient track not found for Level:" << level;
        return;
    }

    m_currentAmbient = track;
    track->setLoopCount(QSoundEffect::Infinite);
    track->setVolume(m_masterVolume * 0.40f);

    qDebug() << "[AudioManager] Starting ambient loop for Level" << level << "Status:" << track->status();

    if (track->status() == QSoundEffect::Ready) {
        track->play();
    } else {
        auto conn = std::make_shared<QMetaObject::Connection>();
        *conn = connect(track, &QSoundEffect::statusChanged, this, [this, track, level, conn]() {
            if (track->status() == QSoundEffect::Ready) {
                disconnect(*conn);
                if (m_soundEnabled && m_currentAmbientLevel == level) {
                    track->setVolume(m_masterVolume * 0.40f);
                    track->play();
                    qDebug() << "[AudioManager] Deferred ambient loop started for Level" << level;
                }
            } else if (track->status() == QSoundEffect::Error) {
                disconnect(*conn);
                qWarning() << "[AudioManager] Failed to load ambient loop for Level" << level;
            }
        });
    }
}

void AudioManager::stopAmbient()
{
    if (m_currentAmbient) {
        m_currentAmbient->stop();
        m_currentAmbient = nullptr;
    }
    m_currentAmbientLevel = 0;
}

QUrl AudioManager::soundUrl(const QString &fileName)
{
    return resolveAudioSource(fileName);
}

void AudioManager::startPrologueMusic()
{
    if (!m_soundEnabled) return;

    if (m_prologueFadeTimer && m_prologueFadeTimer->isActive()) {
        m_prologueFadeTimer->stop();
    }

    if (!m_prologuePlayer) {
        m_prologuePlayer = new QMediaPlayer(this);
        m_prologueAudioOutput = new QAudioOutput(this);
        m_prologuePlayer->setAudioOutput(m_prologueAudioOutput);
        m_prologuePlayer->setLoops(QMediaPlayer::Infinite);

        connect(m_prologuePlayer, &QMediaPlayer::errorOccurred, this, [this](QMediaPlayer::Error error, const QString &errorString) {
            qWarning() << "[AudioManager] Prologue media error:" << error << errorString;
            // If FLAC playback failed, automatically fall back to lossless WAV
            QUrl currentUrl = m_prologuePlayer->source();
            if (currentUrl.toString().endsWith(QStringLiteral(".flac"), Qt::CaseInsensitive)) {
                QString wavPath = findSoundFile(QStringLiteral("prologue_final.wav"));
                if (!wavPath.isEmpty()) {
                    QUrl wavUrl = QUrl::fromLocalFile(wavPath);
                    qDebug() << "[AudioManager] Retrying prologue music with WAV fallback:" << wavUrl;
                    m_prologuePlayer->setSource(wavUrl);
                    m_prologuePlayer->play();
                }
            }
        });

        connect(m_prologuePlayer, &QMediaPlayer::playbackStateChanged, this, [](QMediaPlayer::PlaybackState state) {
            qDebug() << "[AudioManager] Prologue playback state changed:" << state;
        });
        connect(m_prologuePlayer, &QMediaPlayer::mediaStatusChanged, this, [](QMediaPlayer::MediaStatus status) {
            qDebug() << "[AudioManager] Prologue media status changed:" << status;
        });
    }

    m_prologueAudioOutput->setVolume(0.70f * m_masterVolume);

    // Look for FLAC first, or fallback to WAV
    QString flacFile = findSoundFile(QStringLiteral("prologue_final.flac"));
    QString wavFile = findSoundFile(QStringLiteral("prologue_final.wav"));

    QString chosenFile = !flacFile.isEmpty() ? flacFile : wavFile;
    if (chosenFile.isEmpty()) {
        qWarning() << "[AudioManager] Neither prologue_final.flac nor prologue_final.wav could be found on disk!";
        return;
    }

    QUrl chosenUrl = QUrl::fromLocalFile(chosenFile);
    qDebug() << "[AudioManager] Starting prologue music from URL:" << chosenUrl;

    if (m_prologuePlayer->source() != chosenUrl) {
        m_prologuePlayer->setSource(chosenUrl);
    }

    m_prologuePlayer->setPosition(0);
    m_prologuePlayer->play();
}

void AudioManager::fadeOutPrologueMusic(int durationMs)
{
    if (!m_prologuePlayer || m_prologuePlayer->playbackState() != QMediaPlayer::PlayingState) {
        return;
    }

    if (!m_prologueFadeTimer) {
        m_prologueFadeTimer = new QTimer(this);
    }
    m_prologueFadeTimer->stop();

    if (durationMs <= 0) {
        stopPrologueMusic();
        return;
    }

    m_prologueFadeStartVolume = m_prologueAudioOutput ? m_prologueAudioOutput->volume() : 0.70f;
    m_prologueFadeStep = 0;
    m_prologueFadeTotalSteps = std::max(1, durationMs / 25);

    m_prologueFadeTimer->disconnect();
    connect(m_prologueFadeTimer, &QTimer::timeout, this, [this]() {
        m_prologueFadeStep++;
        float progress = static_cast<float>(m_prologueFadeStep) / static_cast<float>(m_prologueFadeTotalSteps);
        if (progress >= 1.0f) {
            m_prologueFadeTimer->stop();
            if (m_prologueAudioOutput) {
                m_prologueAudioOutput->setVolume(0.0f);
            }
            if (m_prologuePlayer) {
                m_prologuePlayer->stop();
            }
            qDebug() << "[AudioManager] Prologue music fade-out completed and stopped.";
        } else {
            float vol = m_prologueFadeStartVolume * (1.0f - progress);
            if (m_prologueAudioOutput) {
                m_prologueAudioOutput->setVolume(vol);
            }
        }
    });

    m_prologueFadeTimer->start(25);
}

void AudioManager::stopPrologueMusic()
{
    if (m_prologueFadeTimer && m_prologueFadeTimer->isActive()) {
        m_prologueFadeTimer->stop();
    }
    if (m_prologueAudioOutput) {
        m_prologueAudioOutput->setVolume(0.0f);
    }
    if (m_prologuePlayer) {
        m_prologuePlayer->stop();
        qDebug() << "[AudioManager] Prologue music stopped.";
    }
}

bool AudioManager::isPrologueMusicPlaying() const
{
    return m_prologuePlayer && m_prologuePlayer->playbackState() == QMediaPlayer::PlayingState;
}
