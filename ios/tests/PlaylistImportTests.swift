import Foundation

@main struct PlaylistImportTests {
    static func main() throws {
        let fixture = """
        #EXTM3U
        #EXTINF:-1 group-title="News, Sports",First, Channel
        #EXTVLCOPT:http-referrer=https://example.test/
        https://example.test/first.m3u8
        #EXTINF:-1,HTTP Channel
        http://example.test/blocked.m3u8
        #EXTINF:-1,Café
        https://example.test/second.m3u8
        #EXTINF:-1,Invalid
        not-a-url
        https://example.org/other.m3u8
        """
        let parsed = try PlaylistImport.parse("\u{FEFF}" + fixture.replacingOccurrences(of: "\n", with: "\r\n"))
        precondition(parsed.entries.count == 3)
        precondition(parsed.skipped == 2)
        precondition(parsed.entries[0].name == "First, Channel")
        precondition(parsed.entries[0].url == "https://example.test/first.m3u8")
        precondition(parsed.entries[1].name == "Café")
        precondition(parsed.entries[2].name == "example.org")
        let empty = try PlaylistImport.parse("#EXTM3U\n")
        precondition(empty.entries.isEmpty)
        let utf16 = try PlaylistImport.decode(fixture.data(using: .utf16)!)
        let fromUTF16 = try PlaylistImport.parse(utf16)
        precondition(fromUTF16.entries.count == 3)
        do {
            _ = try PlaylistImport.parse("#EXTM3U\n#EXT-X-TARGETDURATION:10\n#EXTINF:10,\nclip.ts")
            preconditionFailure("HLS manifest must not be imported as a channel playlist")
        } catch PlaylistImport.ImportError.hlsManifest {}
        do {
            _ = try PlaylistImport.decode(Data(repeating: 0, count: PlaylistImport.maximumBytes + 1))
            preconditionFailure("Oversized file must be rejected")
        } catch PlaylistImport.ImportError.tooLarge {}
        let temporary = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString + ".txt")
        defer { try? FileManager.default.removeItem(at: temporary) }
        try fixture.write(to: temporary, atomically: true, encoding: .utf8)
        let recovered = try PlaylistImport.readFile(at: temporary)
        let fromFile = try PlaylistImport.parse(recovered)
        precondition(fromFile.entries.count == 3)
        print("PASS: M3U parser, quoted metadata, UTF-8/UTF-16, HTTPS filtering, empty and invalid imports, HLS detection, file size limit, local TXT reading")
    }
}
