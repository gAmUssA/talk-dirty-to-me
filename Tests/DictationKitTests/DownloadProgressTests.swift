import Foundation
import Synchronization
import Testing

@testable import DictationKit

private final class TransferProtocol: URLProtocol {
    override static func canInit(with request: URLRequest) -> Bool { true }

    override static func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let url = request.url else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        let chunk = Data(repeating: 0x6B, count: 524_288)
        let count = url.lastPathComponent == "small" ? 1 : 8
        let response = URLResponse(
            url: url, mimeType: "application/octet-stream",
            expectedContentLength: count * chunk.count, textEncodingName: nil)
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        for _ in 0..<count { client?.urlProtocol(self, didLoad: chunk) }
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

@Test func asyncDownloadReportsReceivedBytesAtMegabyteBoundaries() async throws {
    let config = URLSessionConfiguration.ephemeral
    config.protocolClasses = [TransferProtocol.self]
    let session = URLSession(configuration: config)
    defer { session.invalidateAndCancel() }
    for size in ["small", "large"] {
        let url = try #require(URL(string: "https://model.invalid/\(size)"))
        let counts = Mutex<[Int64]>([])
        let delegate = DownloadProgress { value in counts.withLock { $0.append(value) } }
        let (local, _) = try await session.download(from: url, delegate: delegate)
        let bytes = try local.resourceValues(forKeys: [.fileSizeKey]).fileSize
        try FileManager.default.removeItem(at: local)
        let events = counts.withLock { $0 }
        if size == "small" {
            #expect(bytes == 524_288)
            #expect(events.isEmpty)
        } else {
            #expect(bytes == 4_194_304)
            #expect(events.last == 4_194_304)
            #expect(events == events.sorted())
            #expect(events.count <= 4)
        }
    }
}
