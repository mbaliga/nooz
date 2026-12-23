import QtQuick 2.12

/** Offline, fetching, or what a fetch could not get: one line, and nothing when there is nothing to say. */
Words {
    visible: text !== ""
    bottomPadding: theme.dp(8)
    size: 13
    dim: true
    text: app.session.offline ? app.tr("offline_on")
        : app.session.refreshing ? app.tr("list_fetching")
        : app.session.lastResult && app.session.lastResult.failed ? app.tr("fetch_some_failed", [app.session.lastResult.failed, app.session.lastResult.tried]) : ""
}
