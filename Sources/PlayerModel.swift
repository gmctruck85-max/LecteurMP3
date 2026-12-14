import Foundation
import AVFoundation
import MediaPlayer

struct Track: Identifiable, Equatable {
    let id = UUID()
    let url: URL
    var name: String { url.deletingPathExtension().lastPathComponent }
}

enum RepeatMode: Int {
    case off, all, one
}

final class PlayerModel: NSObject, ObservableObject, AVAudioPlayerDelegate {
    @Published var tracks: [Track] = []
    @Published var index: Int? = nil
    @Published var isPlaying = false
    @Published var shuffle = false
    @Published var repeatMode: RepeatMode = .off
    @Published var currentTime: TimeInterval = 0
    @Published var duration: TimeInterval = 0
    @Published var message: String? = nil

    private var player: AVAudioPlayer?
    private var timer: Timer?
    private var shuffleOrder: [Int] = []

    /// Dossier de l'app où les chansons sont copiées : elles restent là d'une fois à l'autre.
    private let folder: URL = {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let dir = docs.appendingPathComponent("Musique", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }()

    override init() {
        super.init()
        configureSession()
        configureRemoteCommands()
        loadLibrary()
        NotificationCenter.default.addObserver(self, selector: #selector(handleInterruption(_:)),
                                               name: AVAudioSession.interruptionNotification, object: nil)
    }

    // MARK: - Session audio (permet de jouer en arrière-plan et écran barré)

    private func configureSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(.playback, mode: .default)
            try AVAudioSession.sharedInstance().setActive(true)
        } catch {
            message = "Impossible de préparer l'audio : \(error.localizedDescription)"
        }
    }

    @objc private func handleInterruption(_ note: Notification) {
        guard let info = note.userInfo,
              let raw = info[AVAudioSessionInterruptionTypeKey] as? UInt,
              let type = AVAudioSession.InterruptionType(rawValue: raw) else { return }
        if type == .began {
            isPlaying = false
            updateNowPlaying()
        } else if type == .ended {
            let optRaw = info[AVAudioSessionInterruptionOptionKey] as? UInt ?? 0
            if AVAudioSession.InterruptionOptions(rawValue: optRaw).contains(.shouldResume) {
                play()
            }
        }
    }

    // MARK: - Bibliothèque

    func loadLibrary() {
        let files = (try? FileManager.default.contentsOfDirectory(at: folder, includingPropertiesForKeys: nil)) ?? []
        tracks = files
            .filter { ["mp3", "m4a", "aac", "wav", "aif", "aiff"].contains($0.pathExtension.lowercased()) }
            .sorted { $0.lastPathComponent.localizedStandardCompare($1.lastPathComponent) == .orderedAscending }
            .map { Track(url: $0) }
    }

    func importFiles(_ urls: [URL]) {
        var added = 0
        for src in urls {
            let scoped = src.startAccessingSecurityScopedResource()
            defer { if scoped { src.stopAccessingSecurityScopedResource() } }
            var dest = folder.appendingPathComponent(src.lastPathComponent)
            var n = 2
            while FileManager.default.fileExists(atPath: dest.path) {
                let base = src.deletingPathExtension().lastPathComponent
                dest = folder.appendingPathComponent("\(base) (\(n)).\(src.pathExtension)")
                n += 1
            }
            do {
                try FileManager.default.copyItem(at: src, to: dest)
                added += 1
            } catch {
                message = "« \(src.lastPathComponent) » n'a pas pu être copiée."
            }
        }
        let currentURL = index.map { tracks[$0].url }
        loadLibrary()
        if let u = currentURL { index = tracks.firstIndex { $0.url == u } }
        shuffleOrder = []
        if added > 0 { message = added == 1 ? "1 chanson ajoutée." : "\(added) chansons ajoutées." }
    }

    func delete(at offsets: IndexSet) {
        for i in offsets.sorted(by: >) {
            if i == index { stop() ; index = nil }
            try? FileManager.default.removeItem(at: tracks[i].url)
            tracks.remove(at: i)
            if let cur = index, i < cur { index = cur - 1 }
        }
        shuffleOrder = []
    }

    // MARK: - Lecture

    func select(_ i: Int) {
        guard tracks.indices.contains(i) else { return }
        do {
            player?.stop()
            let p = try AVAudioPlayer(contentsOf: tracks[i].url)
            p.delegate = self
            p.prepareToPlay()
            player = p
            index = i
            duration = p.duration
            currentTime = 0
            play()
        } catch {
            message = "« \(tracks[i].name) » ne joue pas. Le fichier est peut-être abîmé."
        }
    }

    func play() {
        guard let p = player else {
            if !tracks.isEmpty { select(index ?? 0) }
            return
        }
        try? AVAudioSession.sharedInstance().setActive(true)
        p.play()
        isPlaying = true
        startTimer()
        updateNowPlaying()
    }

    func pause() {
        player?.pause()
        isPlaying = false
        updateNowPlaying()
    }

    func toggle() { isPlaying ? pause() : play() }

    func stop() {
        player?.stop()
        player = nil
        isPlaying = false
        timer?.invalidate()
        currentTime = 0
        duration = 0
        updateNowPlaying()
    }

    func seek(to t: TimeInterval) {
        guard let p = player else { return }
        p.currentTime = max(0, min(t, p.duration))
        currentTime = p.currentTime
        updateNowPlaying()
    }

    func next() {
        guard !tracks.isEmpty else { return }
        if shuffle {
            if shuffleOrder.isEmpty {
                shuffleOrder = tracks.indices.filter { $0 != index }.shuffled()
            }
            if let n = shuffleOrder.popLast() { select(n) } else if let i = index { select(i) }
            return
        }
        let n = (index ?? -1) + 1
        if n < tracks.count { select(n) }
        else if repeatMode == .all { select(0) }
        else { pause(); seek(to: 0) }
    }

    func previous() {
        if currentTime > 3 { seek(to: 0); return }
        guard !tracks.isEmpty else { return }
        let n = (index ?? 0) - 1
        if n >= 0 { select(n) }
        else if repeatMode == .all { select(tracks.count - 1) }
        else { seek(to: 0) }
    }

    func cycleRepeat() {
        repeatMode = RepeatMode(rawValue: (repeatMode.rawValue + 1) % 3) ?? .off
    }

    func toggleShuffle() {
        shuffle.toggle()
        shuffleOrder = []
    }

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        if repeatMode == .one, let i = index { select(i) } else { next() }
    }

    private func startTimer() {
        timer?.invalidate()
        timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
            guard let self, let p = self.player else { return }
            self.currentTime = p.currentTime
        }
    }

    // MARK: - Écran barré et écouteurs

    private func configureRemoteCommands() {
        let c = MPRemoteCommandCenter.shared()
        c.playCommand.addTarget { [weak self] _ in self?.play(); return .success }
        c.pauseCommand.addTarget { [weak self] _ in self?.pause(); return .success }
        c.togglePlayPauseCommand.addTarget { [weak self] _ in self?.toggle(); return .success }
        c.nextTrackCommand.addTarget { [weak self] _ in self?.next(); return .success }
        c.previousTrackCommand.addTarget { [weak self] _ in self?.previous(); return .success }
        c.changePlaybackPositionCommand.addTarget { [weak self] e in
            guard let e = e as? MPChangePlaybackPositionCommandEvent else { return .commandFailed }
            self?.seek(to: e.positionTime)
            return .success
        }
    }

    private func updateNowPlaying() {
        guard let i = index, tracks.indices.contains(i) else {
            MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
            return
        }
        MPNowPlayingInfoCenter.default().nowPlayingInfo = [
            MPMediaItemPropertyTitle: tracks[i].name,
            MPMediaItemPropertyArtist: "Lecteur MP3",
            MPMediaItemPropertyPlaybackDuration: duration,
            MPNowPlayingInfoPropertyElapsedPlaybackTime: player?.currentTime ?? 0,
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0
        ]
    }
}
