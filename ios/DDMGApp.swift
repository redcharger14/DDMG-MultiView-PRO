import SwiftUI
import AVKit
import UniformTypeIdentifiers
import WebKit

struct Channel: Codable, Identifiable { var id = UUID(); var name: String; var url: String }
@main struct DDMGApp: App { var body: some Scene { WindowGroup { Wall().preferredColorScheme(.dark) } } }
struct YouTubeView: UIViewRepresentable {
 let id: String
 func makeUIView(context: Context) -> WKWebView { let c = WKWebViewConfiguration(); c.allowsInlineMediaPlayback = true; let w = WKWebView(frame: .zero, configuration: c); w.load(URLRequest(url: URL(string: "https://www.youtube.com/embed/"+id+"?playsinline=1")!)); return w }
 func updateUIView(_ view: WKWebView, context: Context) {}
}
struct Tile: View {
 let channel: Channel?
 let audible: Bool
 let volume: Double
 @State private var player: AVPlayer?
 var youtubeID: String? { guard let s = channel?.url, let u = URLComponents(string:s) else { return nil }; let h = u.host ?? ""; if h == "youtu.be" { return u.path.split(separator:"/").first.map(String.init) }; if ["youtube.com","www.youtube.com","m.youtube.com"].contains(h) { return u.queryItems?.first(where:{$0.name=="v"})?.value ?? u.path.split(separator:"/").dropFirst().first.map(String.init) }; return nil }
 var body: some View { Group { if let id = youtubeID, id.count == 11, id.allSatisfy({$0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")}) { if audible { YouTubeView(id:id) } else { Text("Select Audio to open YouTube") } } else if let player { VideoPlayer(player:player) } else { Text(channel == nil ? "Add channel" : "Loading").foregroundStyle(.secondary) } }.frame(maxWidth:.infinity).aspectRatio(16/9,contentMode:.fit).background(.black).onAppear { if youtubeID == nil, let s=channel?.url, let u=URL(string:s) { let p=AVPlayer(url:u); p.isMuted = !audible; p.volume=Float(volume); player=p; p.play() } }.onChange(of:audible){ _,v in player?.isMuted = !v }.onChange(of:volume){ _,v in player?.volume=Float(v) }.onDisappear { player?.pause() } }
}
struct Wall: View {
 @State private var slots:[Channel?] = Array(repeating:nil,count:4)
 @State private var focus=0
 @State private var target=0
 @State private var volume=0.8
 @State private var show=false
 @State private var importing=false
 @State private var name=""
 @State private var address=""
 @State private var search=""
 @State private var channels:[Channel]=[]
 @State private var message=""
 let gold=Color(red:0.86,green:0.68,blue:0.28)
 var body: some View { VStack(spacing:8) { Text("DDMG MULTIVIEW PRO").font(.headline).tracking(2).foregroundStyle(gold)
 ScrollView(.horizontal){ HStack { ForEach([1,2,4,6,9,12],id:\.self){ n in Button("\(n)"){ slots=Array((slots+Array(repeating:nil,count:12)).prefix(n)); focus=min(focus,n-1) }.tint(slots.count==n ? gold:.gray) }; Button("Save"){ if let d=try? JSONEncoder().encode(slots){UserDefaults.standard.set(d,forKey:"wall");message="Saved"} }; Button("Load"){ if let d=UserDefaults.standard.data(forKey:"wall"),let s=try? JSONDecoder().decode([Channel?].self,from:d),[1,2,4,6,9,12].contains(s.count){slots=s;focus=0} } }.buttonStyle(.bordered) }
 HStack { Image(systemName:"speaker.wave.2"); Slider(value:$volume); Text("Audio \(focus+1)") }.padding(.horizontal)
 GeometryReader { geo in ScrollView { LazyVGrid(columns:Array(repeating:GridItem(.flexible(),spacing:5),count:slots.count==1 ? 1 : slots.count>=9 ? (geo.size.width>700 ? 4:3) : slots.count==6 ? 3:2),spacing:5){ ForEach(slots.indices,id:\.self){ i in VStack(spacing:3){ HStack { Text(slots[i]?.name ?? "Screen \(i+1)").lineLimit(1); Spacer(); Button{focus=i} label:{Image(systemName:focus==i ? "speaker.wave.2.fill":"speaker.slash")}; Button{target=i;show=true} label:{Image(systemName:"plus")}; Button{slots[i]=nil} label:{Image(systemName:"xmark")} }.font(.caption).padding(5); Tile(channel:slots[i],audible:focus==i,volume:volume).id(slots[i]?.id) }.background(Color(white:0.12)).overlay(RoundedRectangle(cornerRadius:6).stroke(focus==i ? gold:.gray,lineWidth:1)) } }.padding(5) } }
 Text(message).font(.caption)
 }.padding(5).tint(gold).sheet(isPresented:$show){ NavigationStack { Form { TextField("Channel name",text:$name); TextField("HTTPS stream URL",text:$address).textInputAutocapitalization(.never).keyboardType(.URL); Button("Play URL"){ if let u=URL(string:address),u.scheme=="https",u.host != nil { slots[target]=Channel(name:name.isEmpty ? u.host! : name,url:address);show=false } }; Button("Import M3U"){importing=true}; TextField("Search channels",text:$search); ForEach(channels.filter{search.isEmpty || $0.name.localizedCaseInsensitiveContains(search)}){ c in Button(c.name){slots[target]=c;show=false} } }.navigationTitle("Channel browser").toolbar{Button("Close"){show=false}}.fileImporter(isPresented:$importing,allowedContentTypes:[.plainText,.data]){ result in if case .success(let u)=result { let access=u.startAccessingSecurityScopedResource();defer{if access{u.stopAccessingSecurityScopedResource()}}; if let s=try? String(contentsOf:u,encoding:.utf8){var label="";channels=s.components(separatedBy:.newlines).compactMap{ line in let l=line.trimmingCharacters(in:.whitespacesAndNewlines);if l.hasPrefix("#EXTINF:"){label=String(l.split(separator:",",maxSplits:1).last ?? "");return nil};guard let url=URL(string:l),url.scheme=="https",url.host != nil else{return nil};let c=Channel(name:label.isEmpty ? l:label,url:l);label="";return c} } } } } } }
}
