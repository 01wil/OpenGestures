// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import AppKit
import Foundation
import Security

/// Finds, verifies and installs new versions from GitHub Releases. The only network access the app makes, and
/// only when the user lets it: once a day if "Check for updates" is on, or on Check Now. Sends no identifiers.
@MainActor @Observable
final class Updater {
    enum State: Equatable {
        case idle
        case checking
        case upToDate
        case available(Release)
        case installing
        case failed(String)
    }

    /// The Ed25519 key release archives are signed with (notes/backup/release-keys, a repo secret for CI).
    static let publicKey = Data(base64Encoded: "yWFLzzXBE+NMXF7fTA8QMj7UEn5DKqHgIK0x2hdpbuU=")!
    static let latestURL = URL(string: "https://api.github.com/repos/01wil/OpenGestures/releases/latest")!
    private static let lastCheckKey = "LastUpdateCheck", announcedKey = "AnnouncedVersion"

    private(set) var state: State = .idle
    /// Called when a daily check finds a version not announced before; returns whether it was shown, and only then
    /// is the version marked as announced.
    @ObservationIgnored var onNewVersion: ((Release) -> Bool)?
    @ObservationIgnored private var timer: Timer?

    private var session: URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.httpAdditionalHeaders = ["User-Agent": "OpenGestures", "Accept": "application/vnd.github+json"]
        config.timeoutIntervalForRequest = 30
        return URLSession(configuration: config)
    }

    static var running: Version? { Version(System.version) }

    /// Starts or stops the daily check.
    func schedule(enabled: Bool) {
        timer?.invalidate()
        timer = nil
        guard enabled else { return }
        checkIfDue()
        timer = Timer.scheduledTimer(withTimeInterval: 3600, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.checkIfDue() }
        }
    }

    private func checkIfDue() {
        let last = UserDefaults.standard.double(forKey: Self.lastCheckKey)
        guard Date().timeIntervalSince1970 - last > 86_400 else { return }
        Task { await check(announce: true) }
    }

    func check(announce: Bool = false) async {
        guard state != .checking, state != .installing else { return }
        state = .checking
        defer { if state == .checking { state = .idle } }
        do {
            let (data, response) = try await session.data(from: Self.latestURL)
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
            guard (response as? HTTPURLResponse)?.statusCode == 200, let release = Release.parse(data) else {
                state = .failed("Couldn’t read the latest release from GitHub.")
                return
            }
            guard let running = Self.running, release.version > running else {
                state = .upToDate
                return
            }
            state = .available(release)
            if announce, UserDefaults.standard.string(forKey: Self.announcedKey) != release.version.description,
               onNewVersion?(release) == true {
                UserDefaults.standard.set(release.version.description, forKey: Self.announcedKey)
            }
        } catch {
            state = .failed("Couldn’t reach GitHub: \(error.localizedDescription)")
        }
    }

    /// Downloads, verifies and swaps in the new version, then relaunches. Any failure leaves the app as it was.
    func install(_ release: Release) async {
        guard state != .installing else { return }
        state = .installing
        do {
            let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                   appropriateFor: Bundle.main.bundleURL, create: true)
            let (zipFile, _) = try await session.download(from: release.archive)
            let (sigFile, _) = try await session.download(from: release.signature)
            let archive = try Data(contentsOf: zipFile), signature = try Data(contentsOf: sigFile)
            guard Release.verify(archive: archive, signature: signature, version: release.version, publicKey: Self.publicKey) else {
                throw Failure("The download isn’t signed by OpenGestures. Nothing was installed.")
            }
            let zip = work.appendingPathComponent("update.zip")
            try archive.write(to: zip)
            let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
            try run("/usr/bin/ditto", ["-x", "-k", zip.path, unpacked.path])
            let items = try FileManager.default.contentsOfDirectory(atPath: unpacked.path).filter { !$0.hasPrefix(".") }
            guard items == ["OpenGestures.app"] else { throw Failure("The download has unexpected contents. Nothing was installed.") }
            let new = unpacked.appendingPathComponent("OpenGestures.app")
            try check(new, expected: release.version)
            try replace(with: new, backup: work)
            relaunch()
        } catch {
            state = .failed((error as? Failure)?.message ?? "The update failed: \(error.localizedDescription)")
        }
    }

    struct Failure: Error { let message: String; init(_ m: String) { message = m } }

    /// Same app, newer version, intact signature.
    private func check(_ app: URL, expected: Version) throws {
        guard let bundle = Bundle(url: app), bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              let v = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String).flatMap(Version.init), v == expected,
              let running = Self.running, v > running else {
            throw Failure("The download isn’t a newer OpenGestures. Nothing was installed.")
        }
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess else {
            throw Failure("The downloaded app’s signature is broken. Nothing was installed.")
        }
        // An official build (signed with a certificate) only accepts a build its designated requirement allows,
        // which also keeps the Accessibility grant. A build made from source moves to the official one.
        if let requirement = Self.ownRequirement(), Self.isCertificateBased(requirement),
           SecStaticCodeCheckValidity(code, flags, requirement) != errSecSuccess {
            throw Failure("The download isn’t signed with OpenGestures’ certificate. Nothing was installed.")
        }
    }

    /// Two renames, the way install.sh does it: the old app goes to the work folder, the new one takes its place.
    private func replace(with new: URL, backup: URL) throws {
        let current = Bundle.main.bundleURL
        let old = backup.appendingPathComponent("OpenGestures-old.app")
        try FileManager.default.moveItem(at: current, to: old)
        do {
            try FileManager.default.moveItem(at: new, to: current)
        } catch {
            do {
                try FileManager.default.moveItem(at: old, to: current)
            } catch {
                throw Failure("The update stopped halfway. Your previous OpenGestures is at \(old.path) and the new one at \(new.path); move either to \(current.deletingLastPathComponent().path).")
            }
            throw Failure("macOS didn’t let OpenGestures replace itself (\(error.localizedDescription)). The download is in \(new.deletingLastPathComponent().path).")
        }
    }

    private func relaunch() {
        let path = Bundle.main.bundleURL.path
        let pid = ProcessInfo.processInfo.processIdentifier
        let p = Process()
        p.executableURL = URL(fileURLWithPath: "/bin/sh")
        p.arguments = ["-c", "while kill -0 \(pid) 2>/dev/null; do sleep 0.2; done; /usr/bin/open \"$0\"", path]
        try? p.run()
        NSApp.terminate(nil)
    }

    private static func ownRequirement() -> SecRequirement? {
        var me: SecCode?, requirement: SecRequirement?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me else { return nil }
        var staticMe: SecStaticCode?
        guard SecCodeCopyStaticCode(me, [], &staticMe) == errSecSuccess, let staticMe,
              SecCodeCopyDesignatedRequirement(staticMe, [], &requirement) == errSecSuccess else { return nil }
        return requirement
    }

    private static func isCertificateBased(_ requirement: SecRequirement) -> Bool {
        var text: CFString?
        guard SecRequirementCopyString(requirement, [], &text) == errSecSuccess, let text else { return false }
        return (text as String).contains("certificate")
    }

    private func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Failure("Couldn’t unpack the download. Nothing was installed.") }
    }
}
