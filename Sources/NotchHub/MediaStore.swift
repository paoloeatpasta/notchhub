import Foundation
import SwiftUI

final class MediaStore: ObservableObject {
    static let shared = MediaStore()

    @Published var title = "Nessuna riproduzione"
    @Published var artist = ""
    @Published var isPlaying = false

    private var pollTimer: Timer?
    private let mediaRemote = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote",
                                     RTLD_NOW | RTLD_LOCAL)

    deinit { pollTimer?.invalidate() }

    func start() {
        poll()
        pollTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { _ in self.poll() }
    }

    private func poll() {
        guard let sym = mediaRemote.flatMap({ dlsym($0, "MRMediaRemoteGetNowPlayingInfo") }) else { return }
        typealias GetNowPlayingInfo = @convention(c) (DispatchQueue, @escaping ([String: Any]) -> Void) -> Void
        let fn = unsafeBitCast(sym, to: GetNowPlayingInfo.self)
        fn(DispatchQueue.main) { [weak self] info in
            self?.title = (info["kMRMediaRemoteNowPlayingInfoTitle"] as? String) ?? "Nessuna riproduzione"
            self?.artist = (info["kMRMediaRemoteNowPlayingInfoArtist"] as? String) ?? ""
            self?.isPlaying = (info["kMRMediaRemoteNowPlayingInfoIsPlaying"] as? Bool) ?? false
        }
    }

    private func sendCommand(_ command: Int) {
        guard let sym = mediaRemote.flatMap({ dlsym($0, "MRMediaRemoteSendCommand") }) else { return }
        typealias SendCommand = @convention(c) (Int, [String: Any]?) -> Bool
        let fn = unsafeBitCast(sym, to: SendCommand.self)
        _ = fn(command, nil)
    }

    func togglePlayPause() { sendCommand(2) }
    func nextTrack() { sendCommand(4) }
    func previousTrack() { sendCommand(5) }
}

struct MediaTab: View {
    @ObservedObject var media: MediaStore

    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "music.note")
                .font(.system(size: 44))
                .foregroundStyle(.secondary)
            Text(media.title).font(.headline).lineLimit(1)
            if !media.artist.isEmpty {
                Text(media.artist).font(.subheadline).foregroundStyle(.secondary).lineLimit(1)
            }
            HStack(spacing: 28) {
                Button { media.previousTrack() } label: { Image(systemName: "backward.fill").font(.title2) }
                Button { media.togglePlayPause() } label: {
                    Image(systemName: media.isPlaying ? "pause.circle.fill" : "play.circle.fill")
                        .font(.system(size: 44))
                }
                Button { media.nextTrack() } label: { Image(systemName: "forward.fill").font(.title2) }
            }
            .buttonStyle(.plain)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
