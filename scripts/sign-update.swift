// SPDX-License-Identifier: GPL-3.0-or-later
//
// Signs an update the way the app verifies it: Ed25519 (CryptoKit, the same library the updater uses) over
// "OpenGestures <version>\n<sha256 of the zip>\n". Then checks the signature against the public key compiled
// into Sources/OpenGestures/Updater.swift, so a wrong key fails the release instead of every user's update.
//
//   swift scripts/sign-update.swift <private-key.pem> <version> <zip> <output.sig> <Updater.swift>
import CryptoKit
import Foundation

func fail(_ message: String) -> Never {
    FileHandle.standardError.write(Data((message + "\n").utf8))
    exit(1)
}

let args = CommandLine.arguments
guard args.count == 6 else { fail("usage: sign-update.swift <key.pem> <version> <zip> <out.sig> <Updater.swift>") }
let (keyPath, version, zipPath, sigPath, updaterPath) = (args[1], args[2], args[3], args[4], args[5])

// PKCS#8 Ed25519 private key in PEM: the 32-byte seed is the last 32 bytes of the DER.
guard let pem = try? String(contentsOfFile: keyPath, encoding: .utf8) else { fail("can't read the key") }
let body = pem.split(separator: "\n").filter { !$0.hasPrefix("-----") }.joined()
guard let der = Data(base64Encoded: body), der.count >= 32,
      let key = try? Curve25519.Signing.PrivateKey(rawRepresentation: der.suffix(32)) else { fail("not an Ed25519 PEM key") }

guard let zip = FileManager.default.contents(atPath: zipPath) else { fail("can't read the zip") }
let hash = SHA256.hash(data: zip).map { String(format: "%02x", $0) }.joined()
let message = Data("OpenGestures \(version)\n\(hash)\n".utf8)
guard let signature = try? key.signature(for: message) else { fail("signing failed") }

guard let source = try? String(contentsOfFile: updaterPath, encoding: .utf8),
      let range = source.range(of: #"publicKey = Data\(base64Encoded: "([A-Za-z0-9+/=]+)"\)"#, options: .regularExpression)
else { fail("no public key in \(updaterPath)") }
let literal = source[range].split(separator: "\"")[1]
guard let pub = Data(base64Encoded: String(literal)), let publicKey = try? Curve25519.Signing.PublicKey(rawRepresentation: pub),
      publicKey.isValidSignature(signature, for: message) else {
    fail("the signature does not verify with the app's public key: wrong OG_UPDATE_KEY?")
}
FileManager.default.createFile(atPath: sigPath, contents: signature)
print("signed and verified \(zipPath)")
