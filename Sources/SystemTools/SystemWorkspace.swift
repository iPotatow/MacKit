import SwiftUI
import AppKit

@MainActor
public final class SystemWorkspace: ObservableObject {
    private lazy var preferences = SystemPreferencesStore.live()
    public init() {}

    public func accessView() -> some View {
        Dashboard()
            .environmentObject(AppState.shared)
            .onAppear { updateGatekeeperUI(appState: AppState.shared) }
            .onReceive(NotificationCenter.default.publisher(for: NSApplication.didBecomeActiveNotification)) { _ in
                let state = AppState.shared
                guard !state.isLoading else { return }
                state.refreshRecentApps()
                updateGatekeeperUI(appState: state)
            }
    }

    public func preferencesView() -> some View {
        SystemPreferencesView(store: preferences)
    }
}

public struct SystemToolSettings: View {
    public init() {}
    public var body: some View { GeneralSettingsTab() }
}
