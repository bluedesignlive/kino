#ifndef WATCHHISTORY_H
#define WATCHHISTORY_H

#include <QObject>
#include <QVariantMap>
#include <QVariantList>

class QSqlDatabase;

class WatchHistory : public QObject
{
    Q_OBJECT

public:
    explicit WatchHistory(QObject *parent = nullptr);

    Q_INVOKABLE void savePosition(const QString &filePath, double position, double duration);
    Q_INVOKABLE QVariantMap getState(const QString &filePath);
    Q_INVOKABLE void removeEntry(const QString &filePath);
    Q_INVOKABLE void clearAll();

private:
    void initDb();
    QString hashPath(const QString &path) const;

    bool m_ready = false;
};

#endif
