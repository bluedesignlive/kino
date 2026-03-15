#include "watchhistory.h"

#include <QCryptographicHash>
#include <QDir>
#include <QSqlDatabase>
#include <QSqlQuery>
#include <QSqlError>
#include <QStandardPaths>
#include <QDebug>

WatchHistory::WatchHistory(QObject *parent) : QObject(parent)
{
    initDb();
}

void WatchHistory::initDb()
{
    QString dataDir = QStandardPaths::writableLocation(QStandardPaths::AppDataLocation);
    QDir().mkpath(dataDir);
    QString dbPath = dataDir + "/kino.db";

    QSqlDatabase db = QSqlDatabase::addDatabase("QSQLITE", "kino_history");
    db.setDatabaseName(dbPath);

    if (!db.open()) {
        qWarning() << "WatchHistory: cannot open db:" << db.lastError().text();
        return;
    }

    QSqlQuery q(db);
    q.exec(R"(
        CREATE TABLE IF NOT EXISTS watch_history (
            file_hash  TEXT PRIMARY KEY,
            file_path  TEXT NOT NULL,
            file_name  TEXT NOT NULL,
            position   REAL NOT NULL,
            duration   REAL NOT NULL,
            updated_at TEXT NOT NULL DEFAULT (datetime('now'))
        )
    )");

    m_ready = true;
}

QString WatchHistory::hashPath(const QString &path) const
{
    return QString::fromUtf8(
        QCryptographicHash::hash(path.toUtf8(), QCryptographicHash::Sha256).toHex().left(16)
    );
}

void WatchHistory::savePosition(const QString &filePath, double position, double duration)
{
    if (!m_ready || filePath.isEmpty() || duration <= 0) return;

    // Don't save if within first 5 seconds or last 30 seconds
    if (position < 5.0) return;
    if (duration - position < 30.0) {
        // Completed — remove entry
        removeEntry(filePath);
        return;
    }

    QString hash = hashPath(filePath);
    QString name = filePath.mid(filePath.lastIndexOf('/') + 1);

    QSqlDatabase db = QSqlDatabase::database("kino_history");
    QSqlQuery q(db);
    q.prepare(R"(
        INSERT OR REPLACE INTO watch_history (file_hash, file_path, file_name, position, duration, updated_at)
        VALUES (?, ?, ?, ?, ?, datetime('now'))
    )");
    q.addBindValue(hash);
    q.addBindValue(filePath);
    q.addBindValue(name);
    q.addBindValue(position);
    q.addBindValue(duration);
    q.exec();
}

QVariantMap WatchHistory::getState(const QString &filePath)
{
    if (!m_ready || filePath.isEmpty()) return {};

    QSqlDatabase db = QSqlDatabase::database("kino_history");
    QSqlQuery q(db);
    q.prepare("SELECT position, duration FROM watch_history WHERE file_hash = ?");
    q.addBindValue(hashPath(filePath));
    if (q.exec() && q.next()) {
        QVariantMap m;
        m["position"] = q.value(0).toDouble();
        m["duration"] = q.value(1).toDouble();
        return m;
    }
    return {};
}

void WatchHistory::removeEntry(const QString &filePath)
{
    if (!m_ready) return;
    QSqlDatabase db = QSqlDatabase::database("kino_history");
    QSqlQuery q(db);
    q.prepare("DELETE FROM watch_history WHERE file_hash = ?");
    q.addBindValue(hashPath(filePath));
    q.exec();
}

void WatchHistory::clearAll()
{
    if (!m_ready) return;
    QSqlDatabase db = QSqlDatabase::database("kino_history");
    QSqlQuery q(db);
    q.exec("DELETE FROM watch_history");
}
