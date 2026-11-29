// SPDX-License-Identifier: GPL-3.0-or-later

import CryptoKit
import Foundation

/// A version like 1.0.0 or 1.2; compared number by number.
public struct Version: Comparable, Sendable, CustomStringConvertible {
    public let parts: [Int]

    public init?(_ text: String) {
        let trimmed = text.hasPrefix("v") ? String(text.dropFirst()) : text
        let parts = trimmed.split(separator: ".").map { Int($0) }
        guard !parts.isEmpty, parts.count <= 4, parts.allSatisfy({ $0 != nil && $0! >= 0 }) else { return nil }
        self.parts = parts.map { $0! }
    }

    public static func < (a: Version, b: Version) -> Bool {
        for i in 0..<max(a.parts.count, b.parts.count) {
            let x = i < a.parts.count ? a.parts[i] : 0, y = i < b.parts.count ? b.parts[i] : 0
            if x != y { return x < y }
        }
        return false
    }

    public static func == (a: Version, b: Version) -> Bool { !(a < b) && !(b < a) }

    public var description: String { parts.map(String.init).joined(separator: ".") }
}

/// The latest GitHub release, as far as the updater needs it. Everything in it comes from the network and is
/// treated as untrusted until the signature checks out.
public struct Release: Sendable, Equatable {
    public var version: Version
    /// The release notes, shown as plain text.
    public var notes: String
    public var archive: URL
    public var signature: URL

    /// Only GitHub's own hosts, over HTTPS.
    static let allowedHosts: Set<String> = ["github.com", "api.github.com", "objects.githubusercontent.com",
                                            "release-assets.githubusercontent.com"]

    public static func allowed(_ url: URL) -> Bool {
        url.scheme == "https" && url.host.map(allowedHosts.contains) == true
    }

    /// Parses the GitHub API's "latest release" JSON. Nil when anything the updater needs is missing or odd.
    public static func parse(_ data: Data) -> Release? {
        struct API: Decodable {
            struct Asset: Decodable { var name: String; var browser_download_url: URL }
            var tag_name: String
            var body: String?
            var draft: Bool?
            var prerelease: Bool?
            var assets: [Asset]
        }
        guard let api = try? JSONDecoder().decode(API.self, from: data), api.draft != true, api.prerelease != true,
              let version = Version(api.tag_name) else { return nil }
        let name = "OpenGestures-\(version).zip"
        guard let zip = api.assets.first(where: { $0.name == name })?.browser_download_url,
              let sig = api.assets.first(where: { $0.name == name + ".sig" })?.browser_download_url,
              allowed(zip), allowed(sig) else { return nil }
        return Release(version: version, notes: api.body ?? "", archive: zip, signature: sig)
    }

    /// What the release key signs: the version and the archive's hash, so a signature cannot be moved to another
    /// version or file.
    public static func signedMessage(version: Version, archive: Data) -> Data {
        let hash = SHA256.hash(data: archive).map { String(format: "%02x", $0) }.joined()
        return Data("OpenGestures \(version)\n\(hash)\n".utf8)
    }

    /// The archive is genuine: signed by the release key for exactly this version.
    public static func verify(archive: Data, signature: Data, version: Version, publicKey: Data) -> Bool {
        guard let key = try? Curve25519.Signing.PublicKey(rawRepresentation: publicKey) else { return false }
        return key.isValidSignature(signature, for: signedMessage(version: version, archive: archive))
    }
}
