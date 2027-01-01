import SwiftUI

struct PlayerView: View {
    let room: RoomState
    let player: RoomPlayer
    let send: (RoomAction) -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var artwork: Artwork?

    var body: some View {
        VStack(spacing: 24) {
            HStack {
                CircleButton(icon: "chevron.down") { dismiss() }
                Spacer()
            }

            Spacer()

            // The cover shrinks a little while paused.
            CoverArt(artwork: artwork)
                .scaleEffect(room.isPlaying ? 1 : 0.85)
                .animation(.spring(duration: 0.4), value: room.isPlaying)

            Spacer()

            if let track = room.currentTrack {
                controls(for: track)
            }
        }
        .padding(28)
        .background {
            LinearGradient(colors: [artwork?.color ?? Theme.card, Theme.background],
                           startPoint: .top, endPoint: .bottom)
                .ignoresSafeArea()
        }
        // Runs again whenever the song changes.
        .task(id: room.currentTrack?.sourceId) {
            artwork = nil
            if let videoId = room.currentTrack?.sourceId {
                artwork = await Artwork.load(videoId)
            }
        }
    }

    private func controls(for track: Track) -> some View {
        VStack(spacing: 20) {
            Text(track.title)
                .font(.title2.bold())
                .multilineTextAlignment(.center)

            // Redraw once a second so the bar moves.
            TimelineView(.periodic(from: .now, by: 1)) { _ in
                let total = max(track.duration, 1)
                ProgressView(value: min(max(player.position, 0), total), total: total)
                    .tint(.white)
            }

            HStack(spacing: 24) {
                CircleButton(icon: room.isPlaying ? "pause.fill" : "play.fill", filled: true) {
                    send(room.isPlaying ? .pause : .play)
                }
                CircleButton(icon: "forward.end.fill") { send(.skip) }
            }
        }
    }
}
