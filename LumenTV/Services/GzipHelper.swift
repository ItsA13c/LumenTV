import Foundation
import zlib

enum GzipHelper {
    /// Returns true if the data begins with the gzip magic bytes (0x1f, 0x8b).
    static func isGzipped(_ data: Data) -> Bool {
        data.count >= 2 && data[data.startIndex] == 0x1f && data[data.index(after: data.startIndex)] == 0x8b
    }

    /// Decompresses gzip-encoded Data using zlib (`inflateInit2_` with windowBits `15 + 32`).
    static func gunzip(_ data: Data) throws -> Data {
        guard !data.isEmpty else { return Data() }
        guard isGzipped(data) else { return data }

        var stream = z_stream()
        var status: Int32 = inflateInit2_(&stream, 15 + 32, ZLIB_VERSION, Int32(MemoryLayout<z_stream>.size))
        guard status == Z_OK else {
            throw NSError(domain: "GzipHelper", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Failed to initialize gzip decoder."])
        }
        defer { inflateEnd(&stream) }

        var output = Data(capacity: data.count * 3)
        let chunkSize = 64 * 1024
        let buffer = UnsafeMutablePointer<UInt8>.allocate(capacity: chunkSize)
        defer { buffer.deallocate() }

        try data.withUnsafeBytes { rawInput in
            guard let baseAddress = rawInput.bindMemory(to: UInt8.self).baseAddress else { return }
            stream.next_in = UnsafeMutablePointer(mutating: baseAddress)
            stream.avail_in = uInt(data.count)

            repeat {
                stream.next_out = buffer
                stream.avail_out = uInt(chunkSize)

                status = inflate(&stream, Z_NO_FLUSH)
                let produced = chunkSize - Int(stream.avail_out)
                if produced > 0 {
                    output.append(buffer, count: produced)
                }

                if status != Z_OK && status != Z_STREAM_END {
                    throw NSError(domain: "GzipHelper", code: Int(status), userInfo: [NSLocalizedDescriptionKey: "Corrupt gzip data (code \(status))."])
                }
            } while status != Z_STREAM_END
        }

        return output
    }
}
