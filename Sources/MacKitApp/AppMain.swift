#if canImport(SwiftUI)
import SwiftUI
import AppKit

@main
struct MacKitApp: App {
    @Environment(\.openWindow) private var openWindow
    @NSApplicationDelegateAdaptor(MacKitAppDelegate.self) private var appDelegate
    @StateObject private var model = AppModel()
    @StateObject private var updater = MacKitUpdater(owner: "iPotatow", repo: "MacKit")

    var body: some Scene {
        Window("MacKit", id: "main") {
            ContentView()
                .tint(CoreColor.accent)
                .environmentObject(model)
                .environmentObject(updater)
                .sheet(isPresented: $updater.sheet) {
                    MacKitStyledUpdateSheet(updater: updater)
                }
                .onAppear {
                    appDelegate.model = model
                    NSApplication.shared.setActivationPolicy(.regular)
                    NSApplication.shared.activate(ignoringOtherApps: true)
                }
        }
        .windowStyle(.hiddenTitleBar)
        .defaultSize(width: MacKitLayout.windowWidth, height: MacKitLayout.windowHeight)
        .windowResizability(.contentMinSize)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("新建下载") {
                    openWindow(id: "main")
                    model.requestSelection(.download)
                    if model.selection == .download {
                        NotificationCenter.default.post(name: .syDownloadFocusDownloadInput, object: nil)
                    }
                }
                .keyboardShortcut("n", modifiers: [.command])
            }

            CommandMenu("导航") {
                navigationCommand("应用放行", section: .access, key: "7")
                navigationCommand("系统偏好", section: .preferences, key: "8")
                navigationCommand("下载", section: .download, key: "1")
                navigationCommand("任务", section: .tasks, key: "2")
                navigationCommand("历史记录", section: .history, key: "3")
                navigationCommand("照片整理", section: .photos, key: "4")
                navigationCommand("EXIF 编辑", section: .exif, key: "6")
                navigationCommand("设置", section: .settings, key: "5")
            }

            CommandGroup(after: .pasteboard) {
                Button("搜索任务或历史记录") {
                    NotificationCenter.default.post(name: .syDownloadFocusSearch, object: nil)
                }
                .keyboardShortcut("f", modifiers: [.command])
                .disabled(model.selection != .tasks && model.selection != .history)
            }

            CommandGroup(replacing: .appInfo) {
                Button("关于 MacKit") {
                    NotificationCenter.default.post(name: .syDownloadShowAbout, object: nil)
                }
            }

            CommandGroup(after: .appInfo) {
                Button("检查更新…") {
                    updater.checkForUpdates(sheet: true, force: true)
                }
                .keyboardShortcut("u", modifiers: [.command, .shift])
            }

            CommandGroup(replacing: .appSettings) {
                Button("设置…") {
                    model.openSettings(.general)
                }
                .keyboardShortcut(",", modifiers: [.command])
            }
        }
    }

    private func navigationCommand(_ title: String, section: AppSection, key: KeyEquivalent) -> some View {
        Button(title) {
            if section == .settings {
                model.openSettings(.general)
            } else {
                model.requestSelection(section)
            }
        }
        .keyboardShortcut(key, modifiers: [.command])
    }
}


extension Notification.Name {
    static let syDownloadNewDownload = Notification.Name("MacKit.newDownload")
    static let syDownloadShowAbout = Notification.Name("MacKit.showAbout")
    static let syDownloadShowSettings = Notification.Name("MacKit.showSettings")
    static let syDownloadFocusDownloadInput = Notification.Name("MacKit.focusDownloadInput")
    static let syDownloadFocusSearch = Notification.Name("MacKit.focusSearch")
}
#else
import Foundation
import MacKitCore

@main
enum MacKitLinuxProbe {
    static func main() {
        let probe = PlatformDetector.detect("https://v.douyin.com/demo").rawValue
        print("MacKit macOS UI requires SwiftUI/AppKit. Core probe OK: \(probe)")
    }
}
#endif
