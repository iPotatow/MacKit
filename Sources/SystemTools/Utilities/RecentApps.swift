//
//  RecentApps.swift
//  MacKit
//

import Foundation

struct RecentApp: Identifiable, Equatable {
    let url: URL
    let installedAt: Date?
    let assessment: Assessment

    enum Assessment: Equatable {
        case accepted, rejected, unknown, missingExecutable

        static func classify(_ status: Int32) -> Self {
            switch status {
            case 0: return .accepted
            case 3: return .rejected
            default: return .unknown
            }
        }
    }

    var id: URL { url }
    var name: String { url.deletingPathExtension().lastPathComponent }
}

enum RecentAppsScanner {
    private static let applicationDirectories = [
        URL(fileURLWithPath: "/Applications", isDirectory: true),
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Applications", isDirectory: true)
    ]

    // macOS keeps the canonical copies of its built-in apps under this directory.
    // Candidate apps are still classified by bundle identifier, so a built-in app
    // located in /Applications is excluded as well.
    private static let macOSBuiltInBundleIdentifiers = bundleIdentifiers(
        in: URL(fileURLWithPath: "/System/Applications", isDirectory: true)
    )

    // Accessed serially by AppState's single background scan.
    private struct Entry {
        let dates: [Date?]
        let checked: Date
        let result: RecentApp.Assessment
    }
    private static var cache: [URL: Entry] = [:]

    private static func assess(_ url: URL) -> RecentApp.Assessment {
        guard let executable = Bundle(url: url)?.executableURL,
              FileManager.default.isExecutableFile(atPath: executable.path) else {
            return .missingExecutable
        }
        let task = Process()
        task.executableURL = URL(fileURLWithPath: "/usr/sbin/spctl")
        task.arguments = ["--assess", "--type", "execute", url.path]
        task.standardOutput = FileHandle.nullDevice
        task.standardError = FileHandle.nullDevice
        let done = DispatchSemaphore(value: 0)
        task.terminationHandler = { _ in done.signal() }
        do { try task.run() } catch { return .unknown }
        guard done.wait(timeout: .now() + 8) == .success else {
            if task.isRunning { task.terminate() }
            return .unknown
        }
        guard task.terminationReason == .exit else { return .unknown }
        return .classify(task.terminationStatus)
    }

    static func scan(force: Bool) -> [RecentApp] {
        let keys: Set<URLResourceKey> = [.isDirectoryKey, .creationDateKey,
            .addedToDirectoryDateKey, .contentModificationDateKey, .attributeModificationDateKey]
        var next: [URL: Entry] = [:]
        let apps = applicationDirectories.flatMap { directory in
            (try? FileManager.default.contentsOfDirectory(
                at: directory,
                includingPropertiesForKeys: Array(keys),
                options: [.skipsHiddenFiles, .skipsPackageDescendants]
            )) ?? []
        }.compactMap { url -> RecentApp? in
            guard url.pathExtension.lowercased() == "app" else { return nil }
            let values = try? url.resourceValues(forKeys: keys)
            guard values?.isDirectory == true,
                  !isMacOSBuiltInApplication(at: url) else { return nil }
            let added = values?.addedToDirectoryDate ?? values?.creationDate
            let dates = [added, values?.contentModificationDate, values?.attributeModificationDate]
            let entry: Entry
            if !force, let old = cache[url], old.dates == dates,
               old.result != .unknown, Date().timeIntervalSince(old.checked) < 300 {
                entry = old
            } else {
                entry = Entry(dates: dates, checked: Date(), result: assess(url))
            }
            next[url] = entry
            return RecentApp(url: url, installedAt: added, assessment: entry.result)
        }
        cache = next
        return Dictionary(grouping: apps, by: \.url)
            .compactMap { $0.value.first }
            .sorted { ($0.installedAt ?? .distantPast) > ($1.installedAt ?? .distantPast) }
    }

    private static func isMacOSBuiltInApplication(at url: URL) -> Bool {
        guard let bundleIdentifier = Bundle(url: url)?.bundleIdentifier else { return false }
        return macOSBuiltInBundleIdentifiers.contains(bundleIdentifier)
    }

    private static func bundleIdentifiers(in directory: URL) -> Set<String> {
        guard let enumerator = FileManager.default.enumerator(
            at: directory,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else {
            return []
        }

        var identifiers = Set<String>()
        for case let url as URL in enumerator {
            guard url.pathExtension.lowercased() == "app",
                  let bundleIdentifier = Bundle(url: url)?.bundleIdentifier else { continue }
            identifiers.insert(bundleIdentifier)
        }
        return identifiers
    }
}
