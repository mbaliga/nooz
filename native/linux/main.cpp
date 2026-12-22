// Nooz for Linux: a window for the QML in /usr/share/nooz. Everything the app does
// is in that QML and in native/src; this file only gives it a name, an icon, a
// remembered size and the desktop's own file dialogs.
#include <QApplication>
#include <QCommandLineParser>
#include <QFile>
#include <QFileDialog>
#include <QIcon>
#include <QQmlApplicationEngine>
#include <QQmlContext>
#include <QSaveFile>
#include <QSettings>
#include <QSize>

class Desktop : public QObject
{
    Q_OBJECT
public:
    using QObject::QObject;

    /** The text of a file the reader picked, or "" when none was, or it could not be read. */
    Q_INVOKABLE QString openText(const QString &title)
    {
        const QString path = QFileDialog::getOpenFileName(nullptr, title, QString(), QStringLiteral("OPML (*.opml *.xml);;* (*)"));
        QFile file(path);
        if (path.isEmpty() || file.size() > 5 * 1024 * 1024 || !file.open(QIODevice::ReadOnly))
            return path.isEmpty() ? QString() : QStringLiteral(" ");
        const QString text = QString::fromUtf8(file.readAll());
        return text.isEmpty() ? QStringLiteral(" ") : text;
    }

    /** 1 when written, -1 when it could not be, 0 when the reader changed their mind. */
    Q_INVOKABLE int saveText(const QString &title, const QString &name, const QString &text)
    {
        const QString path = QFileDialog::getSaveFileName(nullptr, title, name, QStringLiteral("OPML (*.opml)"));
        if (path.isEmpty())
            return 0;
        QSaveFile file(path);
        return file.open(QIODevice::WriteOnly) && file.write(text.toUtf8()) >= 0 && file.commit() ? 1 : -1;
    }

    Q_INVOKABLE QSize windowSize() const { return QSettings().value(QStringLiteral("window"), QSize(1080, 760)).toSize(); }
    Q_INVOKABLE void keepWindowSize(const QSize &size) const { QSettings().setValue(QStringLiteral("window"), size); }
};

int main(int argc, char *argv[])
{
    QCoreApplication::setAttribute(Qt::AA_EnableHighDpiScaling);
    QCoreApplication::setAttribute(Qt::AA_UseHighDpiPixmaps);
    QApplication app(argc, argv);
    QCoreApplication::setApplicationName(QStringLiteral("nooz"));
    QCoreApplication::setApplicationVersion(QStringLiteral(NOOZ_VERSION));
    QGuiApplication::setApplicationDisplayName(QStringLiteral("Nooz"));
    QGuiApplication::setDesktopFileName(QStringLiteral("dev.asystemofcells.nooz"));
    QGuiApplication::setWindowIcon(QIcon::fromTheme(QStringLiteral("dev.asystemofcells.nooz")));

    QCommandLineParser parser;
    parser.setApplicationDescription(QStringLiteral("A news reader for the sources you choose"));
    parser.addHelpOption();
    parser.addVersionOption();
    parser.process(app);

    QQmlApplicationEngine engine;
    Desktop desktop;
    engine.rootContext()->setContextProperty(QStringLiteral("desktop"), &desktop);
    engine.load(QUrl::fromLocalFile(QStringLiteral(NOOZ_DATA "/Main.qml")));
    return engine.rootObjects().isEmpty() ? 1 : app.exec();
}

#include "main.moc"
