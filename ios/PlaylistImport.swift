import Foundation

struct PlaylistEntry {
    let name: String
    let url: String
}

struct PlaylistImport {
    let entries: [PlaylistEntry]
    let skipped: Int

    static let maximumBytes = 16 * 1024 * 1024

    enum ImportError: LocalizedError {
        case tooLarge, notAFile, unreadable, hlsManifest
        var errorDescription: String? {
            switch self {
            case .tooLarge: return "Playlist exceeds 16 MB."
            case .notAFile: return "Choose an M3U, M3U8, or text file, not a folder."
            case .unreadable: return "Unable to read this playlist. Save it locally or paste the playlist text."
            case .hlsManifest: return "This is a single HLS stream. Enter its URL under Stream instead."
            }
        }
    }

    static func readFile(at url: URL) throws -> String {
        let access = url.startAccessingSecurityScopedResource()
        defer { if access { url.stopAccessingSecurityScopedResource() } }
        let coordinator = NSFileCoordinator(filePresenter: nil)
        var coordinationError: NSError?
        var result: Result<String, Error> = .failure(ImportError.unreadable)
        coordinator.coordinate(readingItemAt: url, options: [], error: &coordinationError) { localURL in
            result = Result {
                let values = try localURL.resourceValues(forKeys: [.isDirectoryKey, .fileSizeKey])
                if values.isDirectory == true { throw ImportError.notAFile }
                if let size = values.fileSize, size > maximumBytes { throw ImportError.tooLarge }
                let data = try Data(contentsOf: localURL, options: .mappedIfSafe)
                return try decode(data)
            }
        }
        if let error = coordinationError { throw error }
        return try result.get()
    }

    static func decode(_ data: Data) throws -> String {
        guard data.count <= maximumBytes else { throw ImportError.tooLarge }
        if data.starts(with: [0xFF, 0xFE]) || data.starts(with: [0xFE, 0xFF]) {
            guard let text = String(data: data, encoding: .utf16) else { throw ImportError.unreadable }
            return text
        }
        guard let text = String(data: data, encoding: .utf8) else { throw ImportError.unreadable }
        return text
    }

    static func parse(_ text: String) throws -> PlaylistImport {
        guard text.utf8.count <= maximumBytes else { throw ImportError.tooLarge }
        let trim = CharacterSet.whitespacesAndNewlines.union(CharacterSet(charactersIn: "\u{FEFF}"))
        var name = ""
        var entries: [PlaylistEntry] = []
        var skipped = 0
        for raw in text.components(separatedBy: .newlines) {
            let line = raw.trimmingCharacters(in: trim)
            if line.hasPrefix("#EXT-X-") { throw ImportError.hlsManifest }
            if line.hasPrefix("#EXTINF:") {
                var quoted = false
                name = ""
                for index in line.indices {
                    if line[index] == "\"" { quoted.toggle() }
                    if line[index] == "," && !quoted {
                        name = String(line[line.index(after: index)...]).trimmingCharacters(in: .whitespaces)
                        break
                    }
                }
            } else if !line.isEmpty && !line.hasPrefix("#") {
                if let url = URL(string: line), url.scheme?.lowercased() == "https",
                   let host = url.host, !host.isEmpty {
                    entries.append(PlaylistEntry(name: name.isEmpty ? host : name, url: line))
                } else {
                    skipped += 1
                }
                name = ""
            }
        }
        return PlaylistImport(entries: entries, skipped: skipped)
    }
}
