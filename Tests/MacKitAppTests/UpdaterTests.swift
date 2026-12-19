#if canImport(AppKit)
import Foundation
import XCTest
@testable import MacKitApp

final class UpdaterTests: XCTestCase {
    func testVersionComparisonHandlesPrefixAndMissingPatch() throws {
        let old = try XCTUnwrap(MacKitVersion("v0.2"))
        let current = try XCTUnwrap(MacKitVersion("0.3.0"))
        let newer = try XCTUnwrap(MacKitVersion("v0.3.1-beta"))

        XCTAssertLessThan(old, current)
        XCTAssertLessThan(current, newer)
        XCTAssertEqual(MacKitVersion("v0.3.0"), current)
    }

    func testUpdateEndpointUsesGatePassMirrorRules() throws {
        let original = try XCTUnwrap(URL(string: "https://api.github.com/repos/iPotatow/MacKit/releases"))

        XCTAssertEqual(MacKitUpdateEndpoint.resolve(originalURL: original, source: .github), original)
        XCTAssertEqual(
            MacKitUpdateEndpoint.resolve(originalURL: original, source: .ghProxy)?.absoluteString,
            "https://gh-proxy.com/https://api.github.com/repos/iPotatow/MacKit/releases"
        )
        XCTAssertEqual(
            MacKitUpdateEndpoint.resolve(originalURL: original, source: .ghproxyNet)?.absoluteString,
            "https://ghproxy.net/https://api.github.com/repos/iPotatow/MacKit/releases"
        )
    }

    func testInstallerScriptVerifiesBundleBeforeSwapAndKeepsRollback() throws {
        let staged = URL(fileURLWithPath: "/tmp/Staged/MacKit.app")
        let destination = URL(fileURLWithPath: "/Applications/MacKit.app")
        let root = URL(fileURLWithPath: "/tmp/MacKit/Updates/test")
        let script = MacKitUpdateInstaller.installScript(
            stagedApp: staged,
            destination: destination,
            updateRoot: root,
            backupName: ".MacKit-backup-test",
            expectedBundleIdentifier: "com.ipotatow.MacKit",
            expectedVersion: "0.3.5"
        )

        XCTAssertTrue(script.contains("verify_bundle \"$candidate\""))
        XCTAssertTrue(script.contains("/bin/mv \"$old\" \"$backup\""))
        XCTAssertTrue(script.contains("restore_backup"))
        XCTAssertTrue(script.contains("write_status \"installed\""))
    }

    func testInstallerScriptBoundsParentWaitAndEscalatesTermination() throws {
        let staged = URL(fileURLWithPath: "/tmp/Staged/MacKit.app")
        let destination = URL(fileURLWithPath: "/Applications/MacKit.app")
        let root = URL(fileURLWithPath: "/tmp/MacKit/Updates/test")
        let script = MacKitUpdateInstaller.installScript(
            stagedApp: staged,
            destination: destination,
            updateRoot: root,
            backupName: ".MacKit-backup-test",
            expectedBundleIdentifier: "com.ipotatow.MacKit",
            expectedVersion: "0.3.5",
            parentProcessID: 4321
        )

        XCTAssertTrue(script.contains("wait_for_parent_exit 6"))
        XCTAssertTrue(script.contains("/bin/kill -TERM \"$parent_pid\""))
        XCTAssertTrue(script.contains("wait_for_parent_exit 3"))
        XCTAssertTrue(script.contains("/bin/kill -KILL \"$parent_pid\""))
        XCTAssertTrue(script.contains("write_status \"failed_parent_exit\""))
        XCTAssertLessThan(
            try XCTUnwrap(script.range(of: "failed_parent_exit")?.lowerBound),
            try XCTUnwrap(script.range(of: "/usr/bin/ditto \"$new\" \"$candidate\"")?.lowerBound)
        )
    }
}
#endif
