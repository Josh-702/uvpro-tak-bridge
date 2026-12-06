// Copyright 2026 Josh Howard
// SPDX-License-Identifier: Apache-2.0

import Crypto
import Foundation

/// AES-256-GCM over the AX.25 information field only.
/// The address header, including the source callsign, is not an input.
public struct TeamKey: Equatable {
    public var id: Data
    public var bytes: Data

    public init(bytes: Data) {
        self.bytes = bytes
        self.id = Data(SHA256.hash(data: bytes).prefix(4))
    }

    public static func generate() -> TeamKey {
        TeamKey(bytes: SymmetricKey(size: .bits256).withUnsafeBytes { Data($0) })
    }

    /// Off-air share envelope. This string is the key. It is never an AX.25 frame.
    public var shareText: String {
        "UVBKEY1.\(id.base64EncodedString()).\(bytes.base64EncodedString())"
    }

    /// Eight hex characters from the key id, grouped so two operators can compare them aloud.
    /// The same four bytes are the key id on the air. They are not enough to decrypt.
    public var checkCode: String {
        let hex = Hex.encode(id)
        guard hex.count == 8 else { return hex }
        let split = hex.index(hex.startIndex, offsetBy: 4)
        return "\(hex[..<split]) \(hex[split...])"
    }

    /// Accepts the share text with surrounding or wrapped whitespace. Rejects anything
    /// that is not `UVBKEY1`, a 4-byte id, and the 32 key bytes that hash to that id.
    public static func parseShareText(_ text: String) -> TeamKey? {
        let compact = String(text.filter { !$0.isWhitespace })
        let parts = compact.split(separator: ".", omittingEmptySubsequences: false)
        guard parts.count == 3, parts[0] == "UVBKEY1",
              let id = Data(base64Encoded: String(parts[1])),
              let bytes = Data(base64Encoded: String(parts[2])),
              id.count == 4,
              bytes.count == 32
        else { return nil }
        let key = TeamKey(bytes: bytes)
        guard key.id == id else { return nil }
        return key
    }
}

public enum EmergencyFrame {
    public static let magic = Data("UVB1".utf8)

    public static func isSealed(_ info: Data) -> Bool {
        info.starts(with: magic)
    }

    /// Team mode is the only mode that may seal a payload.
    public static func seal(plaintext: Data, key: TeamKey, mode: OperatingMode, enabled: Bool) -> Data? {
        guard mode == .team, enabled, key.bytes.count == 32 else { return nil }
        do {
            let sealed = try AES.GCM.seal(plaintext, using: SymmetricKey(data: key.bytes))
            guard let combined = sealed.combined else { return nil }
            return magic + key.id + combined
        } catch {
            return nil
        }
    }

    public static func open(sealed: Data, keys: [TeamKey]) -> Data? {
        guard sealed.starts(with: magic), sealed.count > magic.count + 4 + 12 + 16 else { return nil }
        let id = sealed.subdata(in: magic.count..<(magic.count + 4))
        let combined = sealed.subdata(in: (magic.count + 4)..<sealed.count)
        guard let key = keys.first(where: { $0.id == id }) ?? keys.first else { return nil }
        do {
            let box = try AES.GCM.SealedBox(combined: combined)
            return try AES.GCM.open(box, using: SymmetricKey(data: key.bytes))
        } catch {
            return nil
        }
    }
}
