// SPDX-License-Identifier: GPL-3.0-or-later

import AppCore
import AppKit
import Foundation
import Localization
import Security

/// Finds, verifies and installs new versions from GitHub Releases. The only network access the app makes: once a
/// day while "Check for updates" is on (on by default, switchable in onboarding and General), or on Check Now.
/// Sends no identifiers.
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

    /// Every request, redirects included, stays on GitHub's hosts over HTTPS. One session for the app's lifetime.
    @ObservationIgnored private lazy var session: URLSession = {
        let config = URLSessionConfiguration.ephemeral
        config.httpAdditionalHeaders = ["User-Agent": "OpenGestures", "Accept": "application/vnd.github+json"]
        config.timeoutIntervalForRequest = 30
        return URLSession(configuration: config, delegate: RedirectGuard(), delegateQueue: nil)
    }()

    /// The release archive is a few MB; anything far larger is not ours.
    static let maxDownload = 100_000_000
    /// The fingerprint of the OpenGestures Release certificate (the pinned leaf in release.yml).
    static let releaseLeaf = "3d820a9206871bae9278ce7b2433139164a3e565"

    /// False for a build signed with another certificate (e.g. the local dev one from make-signing-cert.sh): the
    /// official build would not satisfy its signature requirement, so it gets the release page instead of Install.
    static let canInstall: Bool = {
        guard let requirement = ownRequirement(), isCertificateBased(requirement) else { return true }
        var text: CFString?
        SecRequirementCopyString(requirement, [], &text)
        return (text as String?)?.lowercased().contains(releaseLeaf) == true
    }()

    static var running: Version? { Version(System.version) }

    /// Starts or stops the daily check. On a fresh install the first check waits a day, so the welcome window can
    /// offer the switch before anything is sent.
    func schedule(enabled: Bool, firstRun: Bool = false) {
        timer?.invalidate()
        timer = nil
        if firstRun, UserDefaults.standard.object(forKey: Self.lastCheckKey) == nil {
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
        }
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
            guard state == .checking else { return }
            // Release metadata only from the API host itself.
            guard response.url?.host == Self.latestURL.host else {
                state = .failed(L10n.t("Couldn’t read the latest release from GitHub."))
                return
            }
            UserDefaults.standard.set(Date().timeIntervalSince1970, forKey: Self.lastCheckKey)
            guard (response as? HTTPURLResponse)?.statusCode == 200, let release = Release.parse(data) else {
                state = .failed(L10n.t("Couldn’t read the latest release from GitHub."))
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
            guard state == .checking else { return }
            state = .failed(L10n.t("Couldn’t reach GitHub: %@", error.localizedDescription))
        }
    }

    /// Downloads, verifies and swaps in the new version, then relaunches. Any failure leaves the app as it was.
    func install(_ release: Release) async {
        guard state != .installing else { return }
        state = .installing
        do {
            let work = try FileManager.default.url(for: .itemReplacementDirectory, in: .userDomainMask,
                                                   appropriateFor: Bundle.main.bundleURL, create: true)
            let archive = try await download(release.archive), signature = try await download(release.signature)
            guard Release.verify(archive: archive, signature: signature, version: release.version, publicKey: Self.publicKey) else {
                throw Failure(L10n.t("The download isn’t signed by OpenGestures. Nothing was installed."))
            }
            let zip = work.appendingPathComponent("update.zip")
            try archive.write(to: zip)
            let unpacked = work.appendingPathComponent("unpacked", isDirectory: true)
            try await Task.detached { try Self.run("/usr/bin/ditto", ["-x", "-k", zip.path, unpacked.path]) }.value
            guard Self.size(of: unpacked) < Int64(Self.maxDownload) * 3 else {
                throw Failure(L10n.t("The download unpacks to far more than an app. Nothing was installed."))
            }
            let items = try FileManager.default.contentsOfDirectory(atPath: unpacked.path).filter { !$0.hasPrefix(".") }
            guard items == ["OpenGestures.app"] else { throw Failure(L10n.t("The download has unexpected contents. Nothing was installed.")) }
            let new = unpacked.appendingPathComponent("OpenGestures.app")
            try check(new, expected: release.version)
            try replace(with: new, backup: work)
            relaunch()
        } catch {
            state = .failed((error as? Failure)?.message ?? L10n.t("The update failed: %@", error.localizedDescription))
        }
    }

    struct Failure: Error { let message: String; init(_ m: String) { message = m } }

    /// A file from the release, only with status 200, and stopped as soon as it grows past the size limit.
    private func download(_ url: URL) async throws -> Data {
        let (bytes, response) = try await session.bytes(from: url)
        guard (response as? HTTPURLResponse)?.statusCode == 200, let final = response.url, Release.allowed(final) else {
            throw Failure(L10n.t("GitHub didn’t deliver the update. Try again later."))
        }
        let tooLarge = Failure(L10n.t("The download is far larger than OpenGestures. Nothing was installed."))
        guard response.expectedContentLength <= Int64(Self.maxDownload) else { throw tooLarge }
        var data = Data()
        data.reserveCapacity(max(Int(response.expectedContentLength), 0))
        for try await byte in bytes {
            data.append(byte)
            if data.count > Self.maxDownload { throw tooLarge }
        }
        return data
    }

    private static func size(of folder: URL) -> Int64 {
        let keys: [URLResourceKey] = [.totalFileAllocatedSizeKey, .isSymbolicLinkKey]
        var total: Int64 = 0
        for case let url as URL in FileManager.default.enumerator(at: folder, includingPropertiesForKeys: keys) ?? .init() {
            total += Int64((try? url.resourceValues(forKeys: Set(keys)).totalFileAllocatedSize) ?? 0)
        }
        return total
    }

    /// Same app, newer version, intact signature.
    private func check(_ app: URL, expected: Version) throws {
        guard let bundle = Bundle(url: app), bundle.bundleIdentifier == Bundle.main.bundleIdentifier,
              let v = (bundle.infoDictionary?["CFBundleShortVersionString"] as? String).flatMap(Version.init), v == expected,
              let running = Self.running, v > running else {
            throw Failure(L10n.t("The download isn’t a newer OpenGestures. Nothing was installed."))
        }
        var code: SecStaticCode?
        let flags = SecCSFlags(rawValue: kSecCSCheckAllArchitectures | kSecCSStrictValidate | kSecCSCheckNestedCode)
        guard SecStaticCodeCreateWithPath(app as CFURL, [], &code) == errSecSuccess, let code,
              SecStaticCodeCheckValidity(code, flags, nil) == errSecSuccess else {
            throw Failure(L10n.t("The downloaded app’s signature is broken. Nothing was installed."))
        }
        // An official build (signed with a certificate) only accepts a build its designated requirement allows,
        // which also keeps the Accessibility grant. A build made from source moves to the official one.
        if let requirement = Self.ownRequirement(), Self.isCertificateBased(requirement),
           SecStaticCodeCheckValidity(code, flags, requirement) != errSecSuccess {
            throw Failure(L10n.t("The download isn’t signed with OpenGestures’ certificate. Nothing was installed."))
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
                throw Failure(L10n.t("The update stopped halfway. Your previous OpenGestures is at %@ and the new one at %@; move either to %@.", old.path, new.path, current.deletingLastPathComponent().path))
            }
            throw Failure(L10n.t("macOS didn’t let OpenGestures replace itself (%@). The download is in %@.", error.localizedDescription, new.deletingLastPathComponent().path))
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

    nonisolated private static func ownRequirement() -> SecRequirement? {
        var me: SecCode?, requirement: SecRequirement?
        guard SecCodeCopySelf([], &me) == errSecSuccess, let me else { return nil }
        var staticMe: SecStaticCode?
        guard SecCodeCopyStaticCode(me, [], &staticMe) == errSecSuccess, let staticMe,
              SecCodeCopyDesignatedRequirement(staticMe, [], &requirement) == errSecSuccess else { return nil }
        return requirement
    }

    nonisolated private static func isCertificateBased(_ requirement: SecRequirement) -> Bool {
        var text: CFString?
        guard SecRequirementCopyString(requirement, [], &text) == errSecSuccess, let text else { return false }
        return (text as String).contains("certificate")
    }

    nonisolated private static func run(_ tool: String, _ args: [String]) throws {
        let p = Process()
        p.executableURL = URL(fileURLWithPath: tool)
        p.arguments = args
        try p.run()
        p.waitUntilExit()
        guard p.terminationStatus == 0 else { throw Failure(L10n.t("Couldn’t unpack the download. Nothing was installed.")) }
    }
}

/// Refuses any redirect that leaves GitHub's hosts or HTTPS.
private final class RedirectGuard: NSObject, URLSessionTaskDelegate, Sendable {
    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping @Sendable (URLRequest?) -> Void) {
        completionHandler(request.url.map(Release.allowed) == true ? request : nil)
    }
}
