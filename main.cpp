#include <QGuiApplication>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QFileInfo>
#include <clocale>
#include "mpvobject.h"
#include "watchhistory.h"

int main(int argc, char *argv[])
{
    QGuiApplication app(argc, argv);
    std::setlocale(LC_NUMERIC, "C");

    app.setApplicationName("Kino");
    app.setOrganizationName("Kino");
    app.setApplicationVersion("1.0.0");
    app.setDesktopFileName("kino");

    qmlRegisterType<MpvObject>("Kino", 1, 0, "MpvObject");

    WatchHistory history;

    QStringList fileArgs;
    const auto args = app.arguments();
    for (int i = 1; i < args.size(); i++) {
        const QString &a = args[i];
        if (!a.startsWith('-') && (QFileInfo::exists(a) || a.contains("://")))
            fileArgs << a;
    }

    QQmlApplicationEngine engine;
    engine.addImportPath(QStringLiteral(CHI_QML_PATH));
    engine.rootContext()->setContextProperty("WatchHistory", &history);
    engine.rootContext()->setContextProperty("cliFiles", fileArgs);

    engine.load(QUrl(QStringLiteral("qrc:/qml/main.qml")));
    if (engine.rootObjects().isEmpty())
        return -1;

    return app.exec();
}
