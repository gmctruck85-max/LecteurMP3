import SwiftUI
import UniformTypeIdentifiers

private let amber = Color(red: 1.0, green: 0.698, blue: 0.22)
private let teal = Color(red: 0.247, green: 0.816, blue: 0.753)
private let night = Color(red: 0.07, green: 0.086, blue: 0.11)
private let panel = Color(red: 0.106, green: 0.133, blue: 0.169)

struct ContentView: View {
    @EnvironmentObject var player: PlayerModel
    @State private var showImporter = false
    @State private var scrubbing = false
    @State private var scrubValue: Double = 0

    var body: some View {
        NavigationStack {
            VStack(spacing: 16) {
                header
                controls
                library
            }
            .padding(.horizontal, 16)
            .background(night.ignoresSafeArea())
            .navigationTitle("Lecteur MP3")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button { showImporter = true } label: {
                        Label("Ajouter", systemImage: "plus.circle.fill")
                    }
                    .tint(amber)
                }
            }
            .fileImporter(isPresented: $showImporter,
                          allowedContentTypes: [.audio, .mp3],
                          allowsMultipleSelection: true) { result in
                if case .success(let urls) = result { player.importFiles(urls) }
            }
            .alert(player.message ?? "", isPresented: Binding(
                get: { player.message != nil },
                set: { if !$0 { player.message = nil } })) {
                Button("OK", role: .cancel) {}
            }
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(currentName)
                .font(.title3.weight(.semibold))
                .foregroundStyle(amber)
                .lineLimit(1)
            Text(subtitle)
                .font(.subheadline)
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .background(Color.black.opacity(0.5), in: RoundedRectangle(cornerRadius: 12))
    }

    private var controls: some View {
        VStack(spacing: 12) {
            Slider(value: Binding(
                get: { scrubbing ? scrubValue : player.currentTime },
                set: { scrubValue = $0 }),
                   in: 0...max(player.duration, 1),
                   onEditingChanged: { editing in
                       if editing { scrubbing = true; scrubValue = player.currentTime }
                       else { player.seek(to: scrubValue); scrubbing = false }
                   })
                .tint(amber)
            HStack {
                Text(fmt(scrubbing ? scrubValue : player.currentTime))
                Spacer()
                Text(fmt(player.duration))
            }
            .font(.footnote.monospacedDigit())
            .foregroundStyle(.secondary)

            HStack(spacing: 22) {
                circleButton("shuffle", on: player.shuffle) { player.toggleShuffle() }
                circleButton("backward.end.fill") { player.previous() }
                Button { player.toggle() } label: {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 30, weight: .bold))
                        .frame(width: 72, height: 72)
                        .background(amber, in: Circle())
                        .foregroundStyle(.black)
                }
                .accessibilityLabel(player.isPlaying ? "Pause" : "Lecture")
                circleButton("forward.end.fill") { player.next() }
                circleButton(player.repeatMode == .one ? "repeat.1" : "repeat", on: player.repeatMode != .off) { player.cycleRepeat() }
            }
        }
        .padding(16)
        .background(panel, in: RoundedRectangle(cornerRadius: 18))
    }

    private var library: some View {
        Group {
            if player.tracks.isEmpty {
                VStack(spacing: 12) {
                    Spacer()
                    Image(systemName: "music.note.list").font(.system(size: 44)).foregroundStyle(.secondary)
                    Text("Aucune chanson pour l'instant.").foregroundStyle(.secondary)
                    Button("Ajouter des chansons") { showImporter = true }
                        .buttonStyle(.borderedProminent)
                        .tint(amber)
                        .foregroundStyle(.black)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            } else {
                List {
                    ForEach(Array(player.tracks.enumerated()), id: \.element.id) { i, t in
                        Button { player.select(i) } label: {
                            HStack(spacing: 12) {
                                Text(verbatim: i == player.index && player.isPlaying ? "▶" : String(i + 1))
                                    .font(.footnote.monospacedDigit())
                                    .foregroundStyle(i == player.index ? AnyShapeStyle(teal) : AnyShapeStyle(.secondary))
                                    .frame(width: 28, alignment: .trailing)
                                Text(t.name).lineLimit(1)
                                    .foregroundStyle(i == player.index ? AnyShapeStyle(teal) : AnyShapeStyle(.primary))
                            }
                        }
                        .listRowBackground(i == player.index ? teal.opacity(0.15) : panel)
                    }
                    .onDelete { player.delete(at: $0) }
                }
                .listStyle(.plain)
                .scrollContentBackground(.hidden)
            }
        }
    }

    private func circleButton(_ icon: String, on: Bool = false, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 46, height: 46)
                .background(on ? teal : Color.white.opacity(0.1), in: Circle())
                .foregroundStyle(on ? Color.black : Color.white)
        }
    }

    private var currentName: String {
        if let i = player.index, player.tracks.indices.contains(i) { return player.tracks[i].name }
        return "Aucune chanson"
    }

    private var subtitle: String {
        if let i = player.index { return "Chanson \(i + 1) sur \(player.tracks.count)" }
        return player.tracks.isEmpty ? "Touche + pour ajouter des MP3" : "Touche une chanson pour commencer"
    }

    private func fmt(_ t: TimeInterval) -> String {
        guard t.isFinite else { return "0:00" }
        let s = Int(t)
        return "\(s / 60):" + String(format: "%02d", s % 60)
    }
}
