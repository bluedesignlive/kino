#ifndef MPVOBJECT_H
#define MPVOBJECT_H

#include <QQuickFramebufferObject>
#include <QVariantList>
#include <QVariantMap>

struct mpv_handle;
struct mpv_render_context;

class MpvObject : public QQuickFramebufferObject
{
    Q_OBJECT

    Q_PROPERTY(double position READ position NOTIFY positionChanged)
    Q_PROPERTY(double duration READ duration NOTIFY durationChanged)
    Q_PROPERTY(bool playing READ playing NOTIFY playingChanged)
    Q_PROPERTY(double volume READ volume WRITE setVolume NOTIFY volumeChanged)
    Q_PROPERTY(bool muted READ muted WRITE setMuted NOTIFY mutedChanged)
    Q_PROPERTY(double speed READ speed WRITE setSpeed NOTIFY speedChanged)
    Q_PROPERTY(QString mediaTitle READ mediaTitle NOTIFY mediaTitleChanged)

    Q_PROPERTY(QVariantList audioTracks READ audioTracks NOTIFY tracksChanged)
    Q_PROPERTY(QVariantList subtitleTracks READ subtitleTracks NOTIFY tracksChanged)
    Q_PROPERTY(int currentAudioTrack READ currentAudioTrack WRITE setCurrentAudioTrack NOTIFY currentAudioTrackChanged)
    Q_PROPERTY(int currentSubtitleTrack READ currentSubtitleTrack WRITE setCurrentSubtitleTrack NOTIFY currentSubtitleTrackChanged)
    Q_PROPERTY(bool subtitleVisible READ subtitleVisible WRITE setSubtitleVisible NOTIFY subtitleVisibleChanged)
    Q_PROPERTY(double subtitleDelay READ subtitleDelay WRITE setSubtitleDelay NOTIFY subtitleDelayChanged)

    Q_PROPERTY(QVariantList chapters READ chapters NOTIFY chaptersChanged)
    Q_PROPERTY(int currentChapter READ currentChapter NOTIFY currentChapterChanged)
    Q_PROPERTY(QString currentChapterTitle READ currentChapterTitle NOTIFY currentChapterChanged)

public:
    explicit MpvObject(QQuickItem *parent = nullptr);
    ~MpvObject() override;
    Renderer *createRenderer() const override;

    double position() const { return m_position; }
    double duration() const { return m_duration; }
    bool playing() const { return m_playing; }
    double volume() const { return m_volume; }
    bool muted() const { return m_muted; }
    double speed() const { return m_speed; }
    QString mediaTitle() const { return m_mediaTitle; }

    QVariantList audioTracks() const { return m_audioTracks; }
    QVariantList subtitleTracks() const { return m_subtitleTracks; }
    int currentAudioTrack() const { return m_currentAudioTrack; }
    int currentSubtitleTrack() const { return m_currentSubtitleTrack; }
    bool subtitleVisible() const { return m_subtitleVisible; }
    double subtitleDelay() const { return m_subtitleDelay; }

    QVariantList chapters() const { return m_chapters; }
    int currentChapter() const { return m_currentChapter; }
    QString currentChapterTitle() const;

    Q_INVOKABLE void loadFile(const QString &filePath);
    Q_INVOKABLE void togglePlayPause();
    Q_INVOKABLE void seek(double positionSeconds);
    Q_INVOKABLE void seekRelative(double deltaSeconds);
    Q_INVOKABLE void setVolume(double vol);
    Q_INVOKABLE void setMuted(bool mute);
    Q_INVOKABLE void toggleMute();
    Q_INVOKABLE void setSpeed(double spd);
    Q_INVOKABLE void changeSpeed(double delta);

    Q_INVOKABLE void setCurrentAudioTrack(int id);
    Q_INVOKABLE void setCurrentSubtitleTrack(int id);
    Q_INVOKABLE void setSubtitleVisible(bool vis);
    Q_INVOKABLE void toggleSubtitleVisibility();
    Q_INVOKABLE void cycleAudioTrack();
    Q_INVOKABLE void cycleSubtitleTrack();
    Q_INVOKABLE void addSubtitleFile(const QString &path);
    Q_INVOKABLE void setSubtitleDelay(double ms);
    Q_INVOKABLE void adjustSubtitleDelay(double deltaMs);
    Q_INVOKABLE void frameStepForward();
    Q_INVOKABLE void frameStepBackward();

    Q_INVOKABLE void nextChapter();
    Q_INVOKABLE void previousChapter();
    Q_INVOKABLE void setChapter(int index);

signals:
    void positionChanged();
    void durationChanged();
    void playingChanged();
    void volumeChanged();
    void mutedChanged();
    void speedChanged();
    void mediaTitleChanged();
    void tracksChanged();
    void currentAudioTrackChanged();
    void currentSubtitleTrackChanged();
    void subtitleVisibleChanged();
    void subtitleDelayChanged();
    void chaptersChanged();
    void currentChapterChanged();
    void renderReady();
    void fileLoaded();
    void fileEnded();

private slots:
    void processEvents();

private:
    static void onMpvWakeup(void *ctx);
    static void onMpvUpdate(void *ctx);
    void fetchTracks();
    void fetchChapters();
    QString channelLayoutName(int count) const;
    static QString langCodeToName(const QString &code);

    mpv_handle *m_mpv = nullptr;
    mpv_render_context *m_mpvGL = nullptr;

    double m_position = 0;
    double m_duration = 0;
    bool m_playing = false;
    double m_volume = 100;
    bool m_muted = false;
    double m_speed = 1.0;
    QString m_mediaTitle;

    QVariantList m_audioTracks;
    QVariantList m_subtitleTracks;
    int m_currentAudioTrack = 0;
    int m_currentSubtitleTrack = 0;
    bool m_subtitleVisible = true;
    double m_subtitleDelay = 0;

    QVariantList m_chapters;
    int m_currentChapter = -1;

    friend class MpvRenderer;
};

#endif
