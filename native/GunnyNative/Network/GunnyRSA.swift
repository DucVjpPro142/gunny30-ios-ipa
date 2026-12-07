import Foundation
import Security

enum GunnyRSA {
    static func encryptPKCS1v15(plain: Data, modulusBase64: String, exponentBase64: String) -> Data? {
        guard let modData = Data(base64Encoded: modulusBase64),
              let expData = Data(base64Encoded: exponentBase64) else {
            return nil
        }
        let derKey = buildRSAPublicKeyDER(modulus: [UInt8](modData), exponent: [UInt8](expData))
        let attrs: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPublic,
            kSecAttrKeySizeInBits: modData.count * 8
        ]
        var err: Unmanaged<CFError>?
        guard let secKey = SecKeyCreateWithData(derKey as CFData, attrs as CFDictionary, &err) else {
            return nil
        }
        guard let cipher = SecKeyCreateEncryptedData(secKey, .rsaEncryptionPKCS1, plain as CFData, &err) else {
            return nil
        }
        return cipher as Data
    }

    static func buildSocketLoginCipher(
        username: String,
        tempPassword: String,
        newKey8: [UInt8],
        modulusBase64: String,
        exponentBase64: String
    ) -> Data? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute, .second], from: Date())
        let year = UInt16(comps.year ?? 2026)

        var payload = [UInt8]()
        payload.append(UInt8((year >> 8) & 0xFF))
        payload.append(UInt8(year & 0xFF))
        payload.append(UInt8(comps.month ?? 1))
        payload.append(UInt8(comps.day ?? 1))
        payload.append(UInt8(comps.hour ?? 0))
        payload.append(UInt8(comps.minute ?? 0))
        payload.append(UInt8(comps.second ?? 0))
        payload.append(contentsOf: newKey8.prefix(8))
        payload.append(contentsOf: "\(username),\(tempPassword)".utf8)

        return encryptPKCS1v15(plain: Data(payload), modulusBase64: modulusBase64, exponentBase64: exponentBase64)
    }

    private static func buildRSAPublicKeyDER(modulus: [UInt8], exponent: [UInt8]) -> Data {
        let modASN1 = encodeASN1Integer(modulus)
        let expASN1 = encodeASN1Integer(exponent)
        let seqBody = modASN1 + expASN1
        return Data([0x30] + encodeASN1Length(seqBody.count) + seqBody)
    }

    private static func encodeASN1Integer(_ raw: [UInt8]) -> [UInt8] {
        var bytes = raw
        while bytes.count > 1 && bytes.first == 0 {
            bytes.removeFirst()
        }
        if let first = bytes.first, (first & 0x80) != 0 {
            bytes.insert(0x00, at: 0)
        }
        return [0x02] + encodeASN1Length(bytes.count) + bytes
    }

    private static func encodeASN1Length(_ len: Int) -> [UInt8] {
        if len < 0x80 {
            return [UInt8(len)]
        } else if len <= 0xFF {
            return [0x81, UInt8(len)]
        } else {
            return [0x82, UInt8((len >> 8) & 0xFF), UInt8(len & 0xFF)]
        }
    }
}
