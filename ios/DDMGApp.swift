import SwiftUI
import AVKit
import UniformTypeIdentifiers
import WebKit

private let gold = Color(red: 0.88, green: 0.71, blue: 0.34)
private let panel = Color(red: 0.08, green: 0.09, blue: 0.11)
private let wallBackground = Color(red: 0.025, green: 0.03, blue: 0.04)
private let counts = [1, 2, 4, 6, 9, 12]

struct Channel: Codable, Identifiable {
    var id = UUID()
    var name: String
    var url: String

    var youtubeID: String? {
        guard let u = URLComponents(string: url) else { return nil }
        let host = u.host?.lowercased() ?? ""
        let parts = u.path.split(separator: "/").map(String.init)
        let candidate: String?
        if host == "youtu.be" {
            candidate = parts.first
        } else if ["youtube.com", "www.youtube.com", "m.youtube.com"].contains(host) {
            candidate = u.queryItems?.first(where: { $0.name == "v" })?.value
                ?? (parts.count >= 2 && ["embed", "live", "shorts"].contains(parts[0]) ? parts[1] : nil)
        } else { candidate = nil }
        guard let id = candidate, id.count == 11,
              id.allSatisfy({ $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_") }) else { return nil }
        return id
    }
}

@main struct DDMGApp: App {
    var body: some Scene { WindowGroup { Wall().preferredColorScheme(.dark) } }
}

struct YouTubeView: UIViewRepresentable {
    let id: String
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        let web = WKWebView(frame: .zero, configuration: config)
        web.isOpaque = false
        web.backgroundColor = .black
        web.scrollView.isScrollEnabled = false
        if let url = URL(string: "https://www.youtube.com/embed/" + id + "?playsinline=1") {
            web.load(URLRequest(url: url))
        }
        return web
    }
    func updateUIView(_ view: WKWebView, context: Context) {}
}

struct Tile: View {
    let channel: Channel?
    let audible: Bool
    let volume: Double
    let addChannel: () -> Void
    @State private var player: AVPlayer?

    var body: some View {
        GeometryReader { geometry in
            ZStack {
                Color.black
                if let id = channel?.youtubeID {
                    if audible { YouTubeView(id: id).id(id) }
                    else {
                        VStack(spacing: 5) {
                            Image(systemName: "speaker.slash").font(.title3)
                            if geometry.size.width >= 120 && geometry.size.height >= 55 {
                                Text("Select audio for YouTube").font(.caption).multilineTextAlignment(.center)
                            }
                        }.foregroundStyle(.secondary)
                    }
                } else if let player {
                    VideoPlayer(player: player)
                } else if channel == nil {
                    Button(action: addChannel) {
                        VStack(spacing: 5) {
                            Image(systemName: "plus.circle")
                                .font(.system(size: min(34, max(15, geometry.size.height * 0.35)), weight: .light))
                                .foregroundStyle(gold)
                            if geometry.size.width >= 105 && geometry.size.height >= 55 {
                                Text("Add channel").font(.caption).lineLimit(1)
                                    .minimumScaleFactor(0.75).foregroundStyle(.secondary)
                            }
                        }.frame(maxWidth: .infinity, maxHeight: .infinity)
                            .contentShape(Rectangle())
                    }.buttonStyle(.plain).accessibilityLabel("Add channel")
                } else {
                    ProgressView().tint(gold).accessibilityLabel("Loading stream")
                }
            }.frame(width: geometry.size.width, height: geometry.size.height).clipped()
        }
        .task(id: channel?.id) {
            player?.pause()
            player = nil
            if let channel, channel.youtubeID == nil, let url = URL(string: channel.url) {
                let next = AVPlayer(url: url)
                next.isMuted = !audible
                next.volume = Float(volume)
                player = next
                next.play()
            }
        }
        .onChange(of: audible) { _, value in player?.isMuted = !value }
        .onChange(of: volume) { _, value in player?.volume = Float(value) }
        .onDisappear { player?.pause() }
    }
}

struct Wall: View {
    @State private var slots: [Channel?] = Array(repeating: nil, count: 4)
    @State private var focus = 0
    @State private var target = 0
    @State private var volume = 0.8
    @State private var show = false
    @State private var importing = false
    @State private var readingPlaylist = false
    @State private var showPlaylistText = false
    @State private var playlistText = ""
    @State private var restoredPlaylist = false
    @State private var name = ""
    @State private var address = ""
    @State private var search = ""
    @State private var channels: [Channel] = []
    @State private var message = ""
    @State private var theater = false
    @State private var ecosystem = false

    var body: some View {
        GeometryReader { viewport in
            let wide = viewport.size.width >= 560
            VStack(spacing: 6) {
                if theater {
                    HStack {
                        Text("DDMG MULTIVIEW").font(.caption.bold()).foregroundStyle(gold).lineLimit(1)
                        Spacer()
                        Button { theater = false } label: {
                            Label("Exit full screen", systemImage: "arrow.down.right.and.arrow.up.left")
                                .font(.caption.bold())
                        }.buttonStyle(.bordered).tint(gold)
                    }
                } else {
                    header
                    if wide {
                        HStack(spacing: 12) { layoutControls; Spacer(minLength: 6); audioControls.frame(maxWidth: 260) }
                    } else {
                        layoutControls
                        audioControls
                    }
                }
                GeometryReader { space in
                    let metrics = GridSizing(count: slots.count, width: space.size.width, height: space.size.height)
                    ZStack(alignment: .topLeading) {
                        ForEach(slots.indices, id: \.self) { i in
                            cell(i, width: metrics.tileWidth, height: metrics.tileHeight)
                                .frame(width: metrics.tileWidth, height: metrics.tileHeight)
                                .position(metrics.center(index: i))
                        }
                    }
                    .frame(width: space.size.width, height: space.size.height)
                    .clipped()
                }
                if !message.isEmpty && !theater {
                    Text(message).font(.caption2).lineLimit(1).foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .frame(width: viewport.size.width, height: viewport.size.height, alignment: .top)
        }
        .background(wallBackground.ignoresSafeArea())
        .tint(gold)
        .statusBar(hidden: theater)
        .sheet(isPresented: $show) { channelBrowser }
        .sheet(isPresented: $ecosystem) {
            NavigationStack {
                List {
                    Section("DDMG Television") {
                        Link("DDMGTV PRO 3.0 — 16 channels", destination: URL(string: "https://ddmgtv-pro3.netlify.app")!)
                        Link("Community & Creator Center", destination: URL(string: "https://ddmgtv-pro3.netlify.app/community.html")!)
                        Link("Original Hooks Lab", destination: URL(string: "https://ddmgtv-hooks-lab.earlethomas41.chatgpt.site")!)
                    }
                    Section {
                        Text("TV and community open in your browser. The staging site may require Netlify access. Your saved multiview layouts and playlists remain on this device.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                .navigationTitle("DDMG Ecosystem")
                .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { ecosystem = false } } }
                .tint(gold)
            }
        }
        .onAppear {
            if !restoredPlaylist {
                restoredPlaylist = true
                restorePlaylist()
            }
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            Image("BrandLogo")
                .resizable()
                .scaledToFit()
                .frame(width: 36, height: 36)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("DDMG MULTIVIEW PRO").font(.system(size: 15, weight: .bold))
                    .tracking(0.7).foregroundStyle(gold).lineLimit(1).minimumScaleFactor(0.65)
            }
            Spacer(minLength: 4)
            Button { theater = true } label: {
                Image(systemName: "arrow.up.left.and.arrow.down.right")
                    .frame(width: 34, height: 34)
            }.buttonStyle(.plain).accessibilityLabel("Full screen")
            Menu {
                Button("DDMGTV & Community", systemImage: "tv") { ecosystem = true }
                Button("Save layout", systemImage: "square.and.arrow.down", action: saveLayout)
                Button("Load layout", systemImage: "folder", action: loadLayout)
                Button("Add channel", systemImage: "plus") { openPicker(focus) }
            } label: {
                Image(systemName: "ellipsis.circle").font(.system(size: 23))
                    .frame(width: 34, height: 34)
            }.accessibilityLabel("Layout options")
        }.foregroundStyle(gold)
    }

    private var layoutControls: some View {
        HStack(spacing: 5) {
            ForEach(counts, id: \.self) { n in
                Button {
                    resize(n)
                } label: {
                    Text(String(n)).font(.system(size: 14, weight: .semibold))
                        .foregroundStyle(slots.count == n ? Color.black : Color.primary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 31)
                        .background(slots.count == n ? gold : panel,
                                    in: RoundedRectangle(cornerRadius: 7))
                }.buttonStyle(.plain).accessibilityLabel("\(n) screens")
            }
        }.frame(maxWidth: 420)
    }

    private var audioControls: some View {
        HStack(spacing: 8) {
            Button {
                volume = volume > 0 ? 0 : 0.8
            } label: {
                Image(systemName: volume == 0 ? "speaker.slash" : "speaker.wave.2")
                    .frame(width: 30, height: 30)
            }.buttonStyle(.plain).accessibilityLabel(volume == 0 ? "Unmute" : "Mute")
            Slider(value: $volume).accessibilityLabel("Volume")
            Text("Audio \(focus + 1)").font(.caption.bold()).lineLimit(1)
        }.foregroundStyle(gold)
    }

    private func cell(_ i: Int, width: CGFloat, height: CGFloat) -> some View {
        let compact = width < 155 || height < 110
        let headerHeight: CGFloat = min(compact ? 29 : 38, height * 0.42)
        let controlWidth: CGFloat = compact ? 25 : 32
        return VStack(spacing: 0) {
            HStack(spacing: 2) {
                Text(compact ? String(i + 1) : (slots[i]?.name ?? "Screen \(i + 1)"))
                    .font(.system(size: compact ? 10 : 13, weight: .semibold))
                    .lineLimit(1).minimumScaleFactor(0.65)
                Spacer(minLength: 0)
                Button { focus = i } label: {
                    Image(systemName: focus == i ? "speaker.wave.2.fill" : "speaker.slash")
                        .font(.system(size: compact ? 12 : 15))
                        .foregroundStyle(focus == i ? gold : .secondary)
                        .frame(width: controlWidth, height: headerHeight)
                }.accessibilityLabel("Audio screen \(i + 1)")
                Menu {
                    Button("Add or replace channel", systemImage: "plus") { openPicker(i) }
                    if slots[i] != nil {
                        Button("Remove channel", systemImage: "xmark", role: .destructive) { slots[i] = nil }
                    }
                } label: {
                    Image(systemName: "ellipsis.circle")
                        .font(.system(size: compact ? 12 : 17))
                        .frame(width: controlWidth, height: headerHeight)
                }.accessibilityLabel("Screen \(i + 1) options")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, compact ? 3 : 7)
            .frame(height: headerHeight)
            .background(panel)
            Tile(channel: slots[i], audible: focus == i, volume: volume, addChannel: { openPicker(i) })
                .id(i)
                .frame(width: width, height: max(0, height - headerHeight))
        }
        .frame(width: width, height: height)
        .background(Color.black)
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay {
            RoundedRectangle(cornerRadius: 8)
                .strokeBorder(focus == i ? gold : Color.white.opacity(0.18), lineWidth: focus == i ? 2 : 1)
                .allowsHitTesting(false)
        }
    }

    private var channelBrowser: some View {
        NavigationStack {
            Form {
                Section("Stream") {
                    TextField("Channel name", text: $name)
                    TextField("HTTPS stream URL", text: $address)
                        .textInputAutocapitalization(.never).autocorrectionDisabled().keyboardType(.URL)
                    Button("Play URL") {
                        let raw = address.trimmingCharacters(in: .whitespacesAndNewlines)
                        guard let url = URL(string: raw), url.scheme?.lowercased() == "https", let host = url.host else {
                            message = "Enter a valid HTTPS stream URL."
                            return
                        }
                        assign(Channel(name: name.isEmpty ? host : name, url: raw))
                    }
                    if !message.isEmpty { Text(message).font(.caption).foregroundStyle(.secondary) }
                }
                Section("Playlist") {
                    Button("Import M3U / M3U8 / TXT file", systemImage: "doc.badge.plus") { importing = true }
                        .disabled(readingPlaylist)
                    PasteButton(payloadType: String.self) { strings in
                        guard let text = strings.first else { return }
                        importPlaylist(text)
                    }
                    .disabled(readingPlaylist)
                    DisclosureGroup("Paste playlist text", isExpanded: $showPlaylistText) {
                        TextEditor(text: $playlistText)
                            .font(.system(.caption, design: .monospaced))
                            .frame(minHeight: 120)
                            .textInputAutocapitalization(.never)
                            .autocorrectionDisabled()
                            .accessibilityLabel("M3U playlist text")
                        Button("Import pasted playlist", systemImage: "checkmark.circle") {
                            importPlaylist(playlistText)
                        }
                        .disabled(readingPlaylist || playlistText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                    if readingPlaylist { ProgressView("Reading playlist…").tint(gold) }
                    if !channels.isEmpty {
                        Text("\(channels.count) saved channels").font(.caption).foregroundStyle(.secondary)
                        TextField("Search channels", text: $search)
                        ForEach(channels.filter { search.isEmpty || $0.name.localizedCaseInsensitiveContains(search) }) { c in
                            Button(c.name) { assign(c) }
                        }
                        Button("Remove saved playlist", role: .destructive) {
                            removeSavedPlaylist()
                        }
                    } else {
                        Text("Import or paste your playlist once, then choose a channel for each screen.")
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
            }
            .navigationTitle("Screen \(target + 1)")
            .toolbar { ToolbarItem(placement: .cancellationAction) { Button("Close") { show = false } } }
            .tint(gold)
            .fileImporter(isPresented: $importing, allowedContentTypes: playlistFileTypes) { result in
                switch result {
                case .success(let url):
                    readingPlaylist = true
                    message = ""
                    Task { @MainActor in
                        defer { readingPlaylist = false }
                        do {
                            let text = try await Task.detached(priority: .userInitiated) {
                                try PlaylistImport.readFile(at: url)
                            }.value
                            importPlaylist(text)
                        } catch {
                            message = "Can't read the file. Save it under On My iPhone, or paste the playlist text. "
                                + error.localizedDescription
                        }
                    }
                case .failure:
                    message = "File unavailable. Try Paste or save the playlist under On My iPhone."
                }
            }
        }
    }

    private func openPicker(_ i: Int) {
        guard slots.indices.contains(i) else { return }
        target = i
        name = ""
        address = ""
        message = ""
        show = true
    }
    private func assign(_ channel: Channel) {
        guard slots.indices.contains(target) else { return }
        slots[target] = channel
        focus = target
        show = false
        message = ""
    }
    private func resize(_ count: Int) {
        slots = Array((slots + Array(repeating: nil, count: 12)).prefix(count))
        focus = min(focus, count - 1)
    }
    private func saveLayout() {
        if let data = try? JSONEncoder().encode(slots) {
            UserDefaults.standard.set(data, forKey: "wall")
            message = "Layout saved on this device."
        }
    }
    private func loadLayout() {
        if let data = UserDefaults.standard.data(forKey: "wall"),
           let saved = try? JSONDecoder().decode([Channel?].self, from: data), counts.contains(saved.count) {
            slots = saved
            focus = 0
            message = "Layout restored."
        } else { message = "No saved layout." }
    }
    private var playlistFileTypes: [UTType] {
        [.item, .data, .plainText] +
            ["m3u", "m3u8", "txt"].compactMap { UTType(filenameExtension: $0) }
    }

    private func importPlaylist(_ text: String) {
        do {
            let imported = try PlaylistImport.parse(text)
            guard !imported.entries.isEmpty else {
                message = "No HTTPS channels found. HTTP streams are not supported in this version."
                return
            }
            channels = imported.entries.map { Channel(name: $0.name, url: $0.url) }
            search = ""
            playlistText = ""
            showPlaylistText = false
            message = "Imported \(channels.count) channels."
            if imported.skipped > 0 {
                message += " Skipped \(imported.skipped) non-HTTPS or invalid entries."
            }
            if !persistPlaylist() {
                message += " Couldn't save playlist; available until the app closes."
            }
        } catch {
            message = error.localizedDescription
        }
    }

    private func playlistCacheURL() throws -> URL {
        let folder = try FileManager.default.url(for: .applicationSupportDirectory,
                                                  in: .userDomainMask, appropriateFor: nil, create: true)
        return folder.appendingPathComponent("DDMG-ImportedPlaylist.json")
    }

    private func persistPlaylist() -> Bool {
        do {
            var url = try playlistCacheURL()
            let data = try JSONEncoder().encode(channels)
            try data.write(to: url, options: [.atomic, .completeFileProtectionUntilFirstUserAuthentication])
            var values = URLResourceValues()
            values.isExcludedFromBackup = true
            try? url.setResourceValues(values)
            return true
        } catch { return false }
    }

    private func restorePlaylist() {
        guard let url = try? playlistCacheURL(),
              let data = try? Data(contentsOf: url),
              let saved = try? JSONDecoder().decode([Channel].self, from: data) else { return }
        channels = saved
    }

    private func removeSavedPlaylist() {
        do {
            let url = try playlistCacheURL()
            if FileManager.default.fileExists(atPath: url.path) {
                try FileManager.default.removeItem(at: url)
            }
            channels = []
            search = ""
            message = "Saved playlist removed."
        } catch { message = "Unable to remove the saved playlist." }
    }
}
