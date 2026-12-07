import Foundation

final class GunnyCipher {
    static let initialKey: [UInt8] = [174, 191, 86, 120, 171, 205, 239, 241]

    private var sendKey: [UInt8]
    private var receiveKey: [UInt8]

    init() {
        self.sendKey = Self.initialKey
        self.receiveKey = Self.initialKey
    }

    func reset() {
        sendKey = Self.initialKey
        receiveKey = Self.initialKey
    }

    func updateKeys(_ key8: [UInt8]) {
        guard key8.count >= 8 else { return }
        sendKey = Array(key8.prefix(8))
        receiveKey = Array(key8.prefix(8))
    }

    func encryptPacket(_ plain: Data) -> Data {
        guard !plain.isEmpty else { return Data() }
        var out = [UInt8](repeating: 0, count: plain.count)
        let src = [UInt8](plain)
        out[0] = src[0] ^ sendKey[0]
        if src.count > 1 {
            for i in 1..<src.count {
                let kIdx = i & 7
                let nextKey = ((Int(sendKey[kIdx]) + Int(out[i - 1])) ^ i) & 0xFF
                sendKey[kIdx] = UInt8(nextKey)
                let enc = ((Int(src[i]) ^ nextKey) + Int(out[i - 1])) & 0xFF
                out[i] = UInt8(enc)
            }
        }
        return Data(out)
    }

    func peekPacketLength(in buffer: Data, offset: Int) -> Int? {
        guard buffer.count - offset >= 4 else { return nil }
        var tmpKey = receiveKey
        let c0 = buffer[offset]
        let c1 = buffer[offset + 1]
        let c2 = buffer[offset + 2]
        let c3 = buffer[offset + 3]
        let c = [c0, c1, c2, c3]
        var dec = [UInt8](repeating: 0, count: 4)
        dec[0] = c[0] ^ tmpKey[0]
        for i in 1..<4 {
            let kIdx = i & 7
            let nextKey = ((Int(tmpKey[kIdx]) + Int(c[i - 1])) ^ i) & 0xFF
            tmpKey[kIdx] = UInt8(nextKey)
            let p = ((Int(c[i]) - Int(c[i - 1])) & 0xFF) ^ nextKey
            dec[i] = UInt8(p & 0xFF)
        }
        let magic = (Int(dec[0]) << 8) | Int(dec[1])
        let length = (Int(dec[2]) << 8) | Int(dec[3])
        if magic == 29099 && length >= 20 && length <= 32768 {
            return length
        }
        return nil
    }

    func decryptPacket(_ cipherSlice: Data) -> Data {
        let count = cipherSlice.count
        guard count >= 20 else { return Data() }
        let src = [UInt8](cipherSlice)
        var out = [UInt8](repeating: 0, count: count)
        out[0] = src[0] ^ receiveKey[0]
        for i in 1..<count {
            let kIdx = i & 7
            let nextKey = ((Int(receiveKey[kIdx]) + Int(src[i - 1])) ^ i) & 0xFF
            receiveKey[kIdx] = UInt8(nextKey)
            let diff = (Int(src[i]) - Int(src[i - 1])) & 0xFF
            out[i] = UInt8((diff ^ nextKey) & 0xFF)
        }
        return Data(out)
    }
}
