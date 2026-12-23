import SwiftUI

@main
struct NoozApp: App {
    @StateObject private var model = Model()
    @Environment(\.scenePhase) private var phase

    // Pictures come through the system's shared session, which would otherwise keep a site's cookies.
    init() { HTTPCookieStorage.shared.cookieAcceptPolicy = .never }

    var body: some Scene {
        WindowGroup {
            Group {
                if let failure = model.failure {
                    Text(failure).padding()
                } else if model.ready {
                    #if DEBUG
                    if ProcessInfo.processInfo.arguments.contains("-widgets") { FixtureWidgets() } else { MainView() }
                    #else
                    MainView()
                    #endif
                } else {
                    ProgressView()
                }
            }
            .environmentObject(model)
            .environment(\.layoutDirection, model.rightToLeft ? .rightToLeft : .leftToRight)
            .preferredColorScheme(model.theme == "dark" ? .dark : model.theme == "system" ? nil : .light)
            .tint(.primary)
            .task { await model.start() }
            .onChange(of: phase) { if $0 == .active { Task { await model.refreshIfStale() } } }
        }
    }
}
