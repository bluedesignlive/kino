#include "mpvobject.h"

#include <mpv/client.h>
#include <mpv/render_gl.h>

#include <QOpenGLContext>
#include <QOpenGLFramebufferObject>
#include <QQuickWindow>
#include <QDebug>

namespace {

void *get_proc_address(void *, const char *name)
{
    auto *ctx = QOpenGLContext::currentContext();
    return ctx ? reinterpret_cast<void *>(ctx->getProcAddress(QByteArray(name)))
               : nullptr;
}

enum PropId : uint64_t {
    PPosition = 1, PDuration, PPause, PVolume, PMute,
    PSpeed, PTitle, PAid, PSid, PSubVis, PSubDelay, PChapter, PTrackList
};

// Helper to get mpv node property as QVariant
QVariant nodeToVariant(mpv_node *node)
{
    if (!node) return {};
    switch (node->format) {
    case MPV_FORMAT_STRING:  return QString::fromUtf8(node->u.string);
    case MPV_FORMAT_FLAG:    return bool(node->u.flag);
    case MPV_FORMAT_INT64:   return qlonglong(node->u.int64);
    case MPV_FORMAT_DOUBLE:  return node->u.double_;
    case MPV_FORMAT_NODE_ARRAY: {
        QVariantList list;
        for (int i = 0; i < node->u.list->num; i++)
            list.append(nodeToVariant(&node->u.list->values[i]));
        return list;
    }
    case MPV_FORMAT_NODE_MAP: {
        QVariantMap map;
        for (int i = 0; i < node->u.list->num; i++)
            map.insert(QString::fromUtf8(node->u.list->keys[i]),
                       nodeToVariant(&node->u.list->values[i]));
        return map;
    }
    default: return {};
    }
}

} // namespace

// ═══════════════════════════════════════════════════════════
// Renderer
// ═══════════════════════════════════════════════════════════

class MpvRenderer : public QQuickFramebufferObject::Renderer
{
public:
    MpvRenderer(MpvObject *obj) : m_obj(obj)
    {
        mpv_opengl_init_params gl_init{};
        gl_init.get_proc_address = get_proc_address;

        mpv_render_param params[] = {
            { MPV_RENDER_PARAM_API_TYPE,
              const_cast<char *>(MPV_RENDER_API_TYPE_OPENGL) },
            { MPV_RENDER_PARAM_OPENGL_INIT_PARAMS, &gl_init },
            { MPV_RENDER_PARAM_INVALID, nullptr }
        };

        if (mpv_render_context_create(&m_obj->m_mpvGL, m_obj->m_mpv, params) < 0)
            qWarning() << "mpv render context creation failed";
        else
            mpv_render_context_set_update_callback(
                m_obj->m_mpvGL, MpvObject::onMpvUpdate, m_obj);
    }

    ~MpvRenderer() override
    {
        if (m_obj->m_mpvGL) {
            mpv_render_context_set_update_callback(m_obj->m_mpvGL, nullptr, nullptr);
            mpv_render_context_free(m_obj->m_mpvGL);
            m_obj->m_mpvGL = nullptr;
        }
    }

    void render() override
    {
        if (!m_obj->m_mpvGL) return;
        auto *fbo = framebufferObject();
        mpv_opengl_fbo mpfbo{};
        mpfbo.fbo = static_cast<int>(fbo->handle());
        mpfbo.w = fbo->width();
        mpfbo.h = fbo->height();
        int flipY = 0;
        mpv_render_param params[] = {
            { MPV_RENDER_PARAM_OPENGL_FBO, &mpfbo },
            { MPV_RENDER_PARAM_FLIP_Y, &flipY },
            { MPV_RENDER_PARAM_INVALID, nullptr }
        };
        mpv_render_context_render(m_obj->m_mpvGL, params);
    }

    QOpenGLFramebufferObject *createFramebufferObject(const QSize &size) override
    {
        return new QOpenGLFramebufferObject(size);
    }

private:
    MpvObject *m_obj;
};

// ═══════════════════════════════════════════════════════════
// MpvObject
// ═══════════════════════════════════════════════════════════

MpvObject::MpvObject(QQuickItem *parent)
    : QQuickFramebufferObject(parent)
{
    m_mpv = mpv_create();
    if (!m_mpv) { qWarning() << "mpv_create failed"; return; }

    mpv_set_option_string(m_mpv, "terminal", "no");
    mpv_set_option_string(m_mpv, "vo",       "libmpv");
    mpv_set_option_string(m_mpv, "hwdec",    "auto");
    mpv_set_option_string(m_mpv, "keep-open","yes");
    mpv_set_option_string(m_mpv, "sub-auto", "fuzzy");

    if (mpv_initialize(m_mpv) < 0) { qWarning() << "mpv_initialize failed"; return; }

    mpv_observe_property(m_mpv, PPosition,  "time-pos",      MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, PDuration,  "duration",      MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, PPause,     "pause",         MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, PVolume,    "volume",        MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, PMute,      "mute",          MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, PSpeed,     "speed",         MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, PTitle,     "media-title",   MPV_FORMAT_STRING);
    mpv_observe_property(m_mpv, PAid,       "aid",           MPV_FORMAT_INT64);
    mpv_observe_property(m_mpv, PSid,       "sid",           MPV_FORMAT_INT64);
    mpv_observe_property(m_mpv, PSubVis,    "sub-visibility", MPV_FORMAT_FLAG);
    mpv_observe_property(m_mpv, PSubDelay,  "sub-delay",       MPV_FORMAT_DOUBLE);
    mpv_observe_property(m_mpv, PChapter,   "chapter",       MPV_FORMAT_INT64);
    mpv_observe_property(m_mpv, PTrackList, "track-list",    MPV_FORMAT_NODE);

    mpv_set_wakeup_callback(m_mpv, onMpvWakeup, this);
}

MpvObject::~MpvObject()
{
    if (m_mpv) {
        mpv_set_wakeup_callback(m_mpv, nullptr, nullptr);
        mpv_destroy(m_mpv);
    }
}

QQuickFramebufferObject::Renderer *MpvObject::createRenderer() const
{
    if (!m_mpv) return nullptr;
    window()->setPersistentGraphics(true);
    window()->setPersistentSceneGraph(true);
    auto *r = new MpvRenderer(const_cast<MpvObject *>(this));
    QMetaObject::invokeMethod(const_cast<MpvObject *>(this), "renderReady", Qt::QueuedConnection);
    return r;
}

// ── Playback commands ────────────────────────────────────

void MpvObject::loadFile(const QString &filePath)
{
    if (!m_mpv) return;
    QByteArray p = filePath.toUtf8();
    const char *args[] = { "loadfile", p.constData(), nullptr };
    mpv_command_async(m_mpv, 0, args);
}

void MpvObject::togglePlayPause()
{
    if (!m_mpv) return;
    const char *args[] = { "cycle", "pause", nullptr };
    mpv_command_async(m_mpv, 0, args);
}

void MpvObject::seek(double seconds)
{
    if (!m_mpv) return;
    QByteArray val = QByteArray::number(seconds, 'f', 3);
    const char *args[] = { "seek", val.constData(), "absolute", nullptr };
    mpv_command_async(m_mpv, 0, args);
}

void MpvObject::seekRelative(double delta)
{
    if (!m_mpv) return;
    QByteArray val = QByteArray::number(delta, 'f', 3);
    const char *args[] = { "seek", val.constData(), "relative", nullptr };
    mpv_command_async(m_mpv, 0, args);
}

void MpvObject::setVolume(double vol)
{
    if (!m_mpv) return;
    double v = qBound(0.0, vol, 100.0);
    mpv_set_property_async(m_mpv, 0, "volume", MPV_FORMAT_DOUBLE, &v);
}

void MpvObject::setMuted(bool mute)
{
    if (!m_mpv) return;
    int flag = mute ? 1 : 0;
    mpv_set_property_async(m_mpv, 0, "mute", MPV_FORMAT_FLAG, &flag);
}

void MpvObject::toggleMute() { setMuted(!m_muted); }

void MpvObject::setSpeed(double spd)
{
    if (!m_mpv) return;
    double s = qBound(0.25, spd, 3.0);
    mpv_set_property_async(m_mpv, 0, "speed", MPV_FORMAT_DOUBLE, &s);
}

void MpvObject::changeSpeed(double delta) { setSpeed(m_speed + delta); }

// ── Track commands ───────────────────────────────────────

void MpvObject::setCurrentAudioTrack(int id)
{
    if (!m_mpv) return;
    int64_t v = id;
    mpv_set_property_async(m_mpv, 0, "aid", MPV_FORMAT_INT64, &v);
}

void MpvObject::setCurrentSubtitleTrack(int id)
{
    if (!m_mpv) return;
    if (id == 0) {
        const char *val = "no";
        mpv_set_property_async(m_mpv, 0, "sid", MPV_FORMAT_STRING, &val);
    } else {
        int64_t v = id;
        mpv_set_property_async(m_mpv, 0, "sid", MPV_FORMAT_INT64, &v);
    }
}

void MpvObject::setSubtitleVisible(bool vis)
{
    if (!m_mpv) return;
    int flag = vis ? 1 : 0;
    mpv_set_property_async(m_mpv, 0, "sub-visibility", MPV_FORMAT_FLAG, &flag);
}

void MpvObject::toggleSubtitleVisibility() { setSubtitleVisible(!m_subtitleVisible); }

void MpvObject::cycleAudioTrack()
{
    if (m_audioTracks.isEmpty()) return;
    int idx = -1;
    for (int i = 0; i < m_audioTracks.size(); i++) {
        if (m_audioTracks[i].toMap()["id"].toInt() == m_currentAudioTrack) {
            idx = i; break;
        }
    }
    idx = (idx + 1) % m_audioTracks.size();
    setCurrentAudioTrack(m_audioTracks[idx].toMap()["id"].toInt());
}

void MpvObject::cycleSubtitleTrack()
{
    if (m_subtitleTracks.isEmpty()) { setCurrentSubtitleTrack(0); return; }
    int idx = -1;
    for (int i = 0; i < m_subtitleTracks.size(); i++) {
        if (m_subtitleTracks[i].toMap()["id"].toInt() == m_currentSubtitleTrack) {
            idx = i; break;
        }
    }
    idx++;
    if (idx >= m_subtitleTracks.size()) {
        setCurrentSubtitleTrack(0); // None
    } else {
        setCurrentSubtitleTrack(m_subtitleTracks[idx].toMap()["id"].toInt());
    }
}

void MpvObject::addSubtitleFile(const QString &path)
{
    if (!m_mpv) return;
    QByteArray p = path.toUtf8();
    const char *args[] = { "sub-add", p.constData(), nullptr };
    mpv_command_async(m_mpv, 0, args);
}

// ── Chapter commands ─────────────────────────────────────

void MpvObject::nextChapter()
{
    if (!m_mpv || m_chapters.isEmpty()) return;
    int next = qMin(m_currentChapter + 1, m_chapters.size() - 1);
    setChapter(next);
}

void MpvObject::previousChapter()
{
    if (!m_mpv || m_chapters.isEmpty()) return;
    int prev = qMax(m_currentChapter - 1, 0);
    setChapter(prev);
}

void MpvObject::setChapter(int index)
{
    if (!m_mpv) return;
    int64_t v = index;
    mpv_set_property_async(m_mpv, 0, "chapter", MPV_FORMAT_INT64, &v);
}

QString MpvObject::currentChapterTitle() const
{
    if (m_currentChapter < 0 || m_currentChapter >= m_chapters.size())
        return {};
    return m_chapters[m_currentChapter].toMap()["title"].toString();
}

// ── Track parsing ────────────────────────────────────────

QString MpvObject::channelLayoutName(int count) const
{
    switch (count) {
    case 1: return QStringLiteral("Mono");
    case 2: return QStringLiteral("Stereo");
    case 6: return QStringLiteral("5.1");
    case 8: return QStringLiteral("7.1");
    default: return QString::number(count) + QStringLiteral(" ch");
    }
}

void MpvObject::setSubtitleDelay(double ms)
{
    if (!m_mpv) return;
    double secs = ms / 1000.0;
    mpv_set_property_async(m_mpv, 0, "sub-delay", MPV_FORMAT_DOUBLE, &secs);
}

void MpvObject::adjustSubtitleDelay(double deltaMs)
{
    setSubtitleDelay(m_subtitleDelay * 1000.0 + deltaMs);
}

void MpvObject::frameStepForward()
{
    if (!m_mpv) return;
    const char *args[] = { "frame-step", nullptr };
    mpv_command_async(m_mpv, 0, args);
}

void MpvObject::frameStepBackward()
{
    if (!m_mpv) return;
    const char *args[] = { "frame-back-step", nullptr };
    mpv_command_async(m_mpv, 0, args);
}

QString MpvObject::langCodeToName(const QString &code)
{
    if (code.isEmpty()) return {};

    // Common ISO 639-1 and 639-2 codes
    static const QHash<QString, QString> map = {
        {"en", "English"}, {"eng", "English"},
        {"ja", "Japanese"}, {"jpn", "Japanese"},
        {"zh", "Chinese"}, {"zho", "Chinese"}, {"chi", "Chinese"},
        {"ko", "Korean"}, {"kor", "Korean"},
        {"fr", "French"}, {"fre", "French"}, {"fra", "French"},
        {"de", "German"}, {"ger", "German"}, {"deu", "German"},
        {"es", "Spanish"}, {"spa", "Spanish"},
        {"pt", "Portuguese"}, {"por", "Portuguese"},
        {"it", "Italian"}, {"ita", "Italian"},
        {"ru", "Russian"}, {"rus", "Russian"},
        {"ar", "Arabic"}, {"ara", "Arabic"},
        {"hi", "Hindi"}, {"hin", "Hindi"},
        {"th", "Thai"}, {"tha", "Thai"},
        {"vi", "Vietnamese"}, {"vie", "Vietnamese"},
        {"id", "Indonesian"}, {"ind", "Indonesian"},
        {"ms", "Malay"}, {"msa", "Malay"}, {"may", "Malay"},
        {"tl", "Tagalog"}, {"tgl", "Tagalog"},
        {"nl", "Dutch"}, {"dut", "Dutch"}, {"nld", "Dutch"},
        {"pl", "Polish"}, {"pol", "Polish"},
        {"sv", "Swedish"}, {"swe", "Swedish"},
        {"no", "Norwegian"}, {"nor", "Norwegian"},
        {"da", "Danish"}, {"dan", "Danish"},
        {"fi", "Finnish"}, {"fin", "Finnish"},
        {"cs", "Czech"}, {"cze", "Czech"}, {"ces", "Czech"},
        {"sk", "Slovak"}, {"slo", "Slovak"}, {"slk", "Slovak"},
        {"hu", "Hungarian"}, {"hun", "Hungarian"},
        {"ro", "Romanian"}, {"rum", "Romanian"}, {"ron", "Romanian"},
        {"bg", "Bulgarian"}, {"bul", "Bulgarian"},
        {"hr", "Croatian"}, {"hrv", "Croatian"},
        {"sr", "Serbian"}, {"srp", "Serbian"},
        {"uk", "Ukrainian"}, {"ukr", "Ukrainian"},
        {"el", "Greek"}, {"gre", "Greek"}, {"ell", "Greek"},
        {"he", "Hebrew"}, {"heb", "Hebrew"},
        {"tr", "Turkish"}, {"tur", "Turkish"},
        {"fa", "Persian"}, {"per", "Persian"}, {"fas", "Persian"},
        {"bn", "Bengali"}, {"ben", "Bengali"},
        {"ta", "Tamil"}, {"tam", "Tamil"},
        {"te", "Telugu"}, {"tel", "Telugu"},
        {"ml", "Malayalam"}, {"mal", "Malayalam"},
        {"ur", "Urdu"}, {"urd", "Urdu"},
        {"sw", "Swahili"}, {"swa", "Swahili"},
        {"af", "Afrikaans"}, {"afr", "Afrikaans"},
        {"zu", "Zulu"}, {"zul", "Zulu"},
        {"xh", "Xhosa"}, {"xho", "Xhosa"},
        {"st", "Sotho"}, {"sot", "Sotho"},
        {"tn", "Tswana"}, {"tsn", "Tswana"},
        {"ve", "Venda"}, {"ven", "Venda"},
        {"ts", "Tsonga"}, {"tso", "Tsonga"},
        {"nr", "Ndebele"}, {"nbl", "Ndebele"},
        {"ss", "Swati"}, {"ssw", "Swati"},
        {"und", "Undetermined"},
    };

    QString lower = code.toLower();
    auto it = map.find(lower);
    if (it != map.end()) return it.value();

    // Return capitalized code as fallback
    return code.left(1).toUpper() + code.mid(1);
}

void MpvObject::fetchTracks()
{
    if (!m_mpv) return;

    mpv_node node;
    if (mpv_get_property(m_mpv, "track-list", MPV_FORMAT_NODE, &node) < 0) return;

    QVariantList audio, subs;
    QVariant trackList = nodeToVariant(&node);
    mpv_free_node_contents(&node);

    for (const auto &t : trackList.toList()) {
        QVariantMap track = t.toMap();
        QString type = track["type"].toString();

        QVariantMap entry;
        int id = track["id"].toInt();
        entry["id"] = id;

        QString lang = track.value("lang", "").toString();
        QString title = track.value("title", "").toString();
        QString codec = track.value("codec", "").toString();
        bool isDefault = track.value("default", false).toBool();
        bool isExternal = track.value("external", false).toBool();

        entry["language"] = lang;
        entry["title"] = title;
        entry["codec"] = codec;
        entry["isDefault"] = isDefault;
        entry["isExternal"] = isExternal;

        // Resolve language code to readable name
        QString langDisplay = langCodeToName(lang);

        // Build display name: prefer title, then language, then "Track N"
        QString displayName;
        if (!title.isEmpty() && !langDisplay.isEmpty()) {
            displayName = langDisplay + " — " + title;
        } else if (!title.isEmpty()) {
            displayName = title;
        } else if (!langDisplay.isEmpty()) {
            displayName = langDisplay;
        } else {
            displayName = "Track " + QString::number(id);
        }
        entry["displayName"] = displayName;

        // Codec display — uppercase short name
        QString codecUp = codec.toUpper();
        if (codecUp == "SUBRIP") codecUp = "SRT";
        else if (codecUp == "ASS") codecUp = "ASS";
        else if (codecUp == "WEBVTT") codecUp = "VTT";
        else if (codecUp == "HDMV_PGS_SUBTITLE") codecUp = "PGS";
        else if (codecUp == "DVD_SUBTITLE") codecUp = "VOBSUB";
        else if (codecUp == "AAC") codecUp = "AAC";
        else if (codecUp == "OPUS") codecUp = "Opus";
        else if (codecUp == "VORBIS") codecUp = "Vorbis";
        else if (codecUp.startsWith("PCM_")) codecUp = "PCM";
        else if (codecUp == "DTS") codecUp = "DTS";
        else if (codecUp == "AC3" || codecUp == "EAC3") codecUp = codecUp;
        else if (codecUp == "TRUEHD") codecUp = "TrueHD";

        if (type == "audio") {
            int ch = track.value("demux-channel-count", 0).toInt();
            int sr = track.value("demux-samplerate", 0).toInt();
            entry["channels"] = ch;
            entry["channelLayout"] = channelLayoutName(ch);
            entry["sampleRate"] = sr;

            // Build info: "FLAC 5.1" or "AAC Stereo 48kHz"
            QStringList infoParts;
            infoParts << codecUp;
            if (ch > 0) infoParts << channelLayoutName(ch);
            entry["displayInfo"] = infoParts.join(" ");

            // Tags
            QStringList tags;
            if (isDefault) tags << "Default";
            if (isExternal) tags << "External";
            entry["tags"] = tags.join(", ");

            audio.append(entry);
        } else if (type == "sub") {
            QStringList infoParts;
            infoParts << codecUp;
            if (isExternal) infoParts << "[Ext]";
            if (isDefault) infoParts << "[Default]";
            entry["displayInfo"] = infoParts.join(" ");

            subs.append(entry);
        }
    }

    m_audioTracks = audio;
    m_subtitleTracks = subs;
    emit tracksChanged();
}

void MpvObject::fetchChapters()
{
    if (!m_mpv) return;

    mpv_node node;
    if (mpv_get_property(m_mpv, "chapter-list", MPV_FORMAT_NODE, &node) < 0) return;

    QVariantList chaps;
    QVariant chapList = nodeToVariant(&node);
    mpv_free_node_contents(&node);

    int i = 0;
    for (const auto &c : chapList.toList()) {
        QVariantMap ch = c.toMap();
        QVariantMap entry;
        entry["index"] = i;
        entry["title"] = ch.value("title", "Chapter " + QString::number(i + 1)).toString();
        entry["time"] = ch.value("time", 0.0).toDouble();
        chaps.append(entry);
        i++;
    }

    m_chapters = chaps;
    emit chaptersChanged();
}

// ── Callbacks ────────────────────────────────────────────

void MpvObject::onMpvWakeup(void *ctx)
{
    QMetaObject::invokeMethod(static_cast<MpvObject *>(ctx),
                              "processEvents", Qt::QueuedConnection);
}

void MpvObject::onMpvUpdate(void *ctx)
{
    QMetaObject::invokeMethod(static_cast<MpvObject *>(ctx),
                              "update", Qt::QueuedConnection);
}

void MpvObject::processEvents()
{
    if (!m_mpv) return;

    while (auto *ev = mpv_wait_event(m_mpv, 0)) {
        if (ev->event_id == MPV_EVENT_NONE) break;

        switch (ev->event_id) {

        case MPV_EVENT_PROPERTY_CHANGE: {
            auto *p = static_cast<mpv_event_property *>(ev->data);
            if (!p->data) break;

            if (p->format == MPV_FORMAT_DOUBLE) {
                double v = *static_cast<double *>(p->data);
                switch (ev->reply_userdata) {
                case PPosition: m_position = v; emit positionChanged(); break;
                case PDuration: m_duration = v; emit durationChanged(); break;
                case PVolume:   m_volume = v;   emit volumeChanged();   break;
                case PSpeed:    m_speed = v;    emit speedChanged();    break;
                case PSubDelay: m_subtitleDelay = v; emit subtitleDelayChanged(); break;
                }
            } else if (p->format == MPV_FORMAT_FLAG) {
                bool v = *static_cast<int *>(p->data);
                switch (ev->reply_userdata) {
                case PPause:  m_playing = !v;     emit playingChanged();          break;
                case PMute:   m_muted = v;        emit mutedChanged();            break;
                case PSubVis: m_subtitleVisible=v; emit subtitleVisibleChanged();  break;
                }
            } else if (p->format == MPV_FORMAT_STRING) {
                QString v = QString::fromUtf8(*static_cast<char **>(p->data));
                switch (ev->reply_userdata) {
                case PTitle: m_mediaTitle = v; emit mediaTitleChanged(); break;
                }
            } else if (p->format == MPV_FORMAT_INT64) {
                int64_t v = *static_cast<int64_t *>(p->data);
                switch (ev->reply_userdata) {
                case PAid:     m_currentAudioTrack = v;    emit currentAudioTrackChanged(); break;
                case PSid:     m_currentSubtitleTrack = v;  emit currentSubtitleTrackChanged(); break;
                case PChapter: m_currentChapter = v;        emit currentChapterChanged(); break;
                }
            } else if (p->format == MPV_FORMAT_NODE) {
                switch (ev->reply_userdata) {
                case PTrackList: fetchTracks(); break;
                }
            }
            break;
        }

        case MPV_EVENT_FILE_LOADED:
            fetchTracks();
            fetchChapters();
            emit fileLoaded();
            break;

        case MPV_EVENT_END_FILE:
            m_audioTracks.clear();
            m_subtitleTracks.clear();
            m_chapters.clear();
            emit tracksChanged();
            emit chaptersChanged();
            emit fileEnded();
            break;

        default: break;
        }
    }
}
