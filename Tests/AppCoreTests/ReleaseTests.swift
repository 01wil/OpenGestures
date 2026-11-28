// SPDX-License-Identifier: GPL-3.0-or-later

import CryptoKit
import Foundation
import Testing
@testable import AppCore

@Suite struct ReleaseTests {
    @Test func versionsCompareNumberByNumber() {
        #expect(Version("1.0.0")! > Version("0.9.9")!)
        #expect(Version("v1.10")! > Version("1.9.3")!)
        #expect(Version("1.0")! == Version("1.0.0")!)
        #expect(Version("1.0.0-beta") == nil)
        #expect(Version("") == nil)
    }

    func json(tag: String = "v1.2.0", host: String = "github.com", draft: Bool = false) -> Data {
        Data("""
        {"tag_name": "\(tag)", "body": "Notes", "draft": \(draft), "prerelease": false, "assets": [
          {"name": "OpenGestures-1.2.0.zip", "browser_download_url": "https://\(host)/x/OpenGestures-1.2.0.zip"},
          {"name": "OpenGestures-1.2.0.zip.sig", "browser_download_url": "https://\(host)/x/OpenGestures-1.2.0.zip.sig"}
        ]}
        """.utf8)
    }

    @Test func parsesTheLatestRelease() {
        let r = Release.parse(json())
        #expect(r?.version == Version("1.2.0"))
        #expect(r?.notes == "Notes")
        #expect(r?.archive.lastPathComponent == "OpenGestures-1.2.0.zip")
    }

    @Test func rejectsOtherHostsDraftsAndMissingAssets() {
        #expect(Release.parse(json(host: "evil.example")) == nil)
        #expect(Release.parse(json(draft: true)) == nil)
        #expect(Release.parse(json(tag: "v1.3.0")) == nil)  // no assets for 1.3.0
        #expect(Release.parse(Data("{}".utf8)) == nil)
    }

    @Test func signatureBindsArchiveAndVersion() throws {
        let key = Curve25519.Signing.PrivateKey()
        let archive = Data("zip bytes".utf8)
        let v = Version("1.2.0")!
        let sig = try key.signature(for: Release.signedMessage(version: v, archive: archive))
        let pub = key.publicKey.rawRepresentation
        #expect(Release.verify(archive: archive, signature: sig, version: v, publicKey: pub))
        #expect(!Release.verify(archive: archive + Data([0]), signature: sig, version: v, publicKey: pub))
        #expect(!Release.verify(archive: archive, signature: sig, version: Version("1.2.1")!, publicKey: pub))
        #expect(!Release.verify(archive: archive, signature: sig, version: v, publicKey: Curve25519.Signing.PrivateKey().publicKey.rawRepresentation))
    }
}
