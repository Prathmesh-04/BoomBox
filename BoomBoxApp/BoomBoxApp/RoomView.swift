import SwiftUI

struct RoomView: View {
    let name: String
    let room: RoomState
    let player: RoomPlayer
    let errorMessage: String?
    let send: (RoomAction) -> Void
    let leave: () -> Void

    @State private var showPlayer = false
    @State private var artwork: Artwork?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                header
                nowPlaying

                if !player.status.isEmpty {
                    Text(player.status).foregroundStyle(.secondary)
                }

                QueueView(tracks: room.queue, send: send)
            }
            .padding(20)
        }
        .scrollDismissesKeyboard(.immediately)
        .safeAreaInset(edge: .bottom) {
            AddLinkBar(errorMessage: errorMessage, send: send)
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                Text(name.isEmpty ? "Hi there" : "Hi, \(name)")
                    .font(.largeTitle.bold())
                Text("Room \(room.roomCode) - \(room.listenerCount) listening")
                    .foregroundStyle(.secondary)
            }
            Spacer()
            CircleButton(icon: "xmark", action: leave)
        }
    }

    private var nowPlaying: some View {
        VStack(spacing: 16) {
            CoverArt(artwork: artwork)
                .frame(height: 220)

            HStack {
                Text(room.currentTrack?.title ?? "Nothing playing")
                    .font(.title3.bold())
                    .lineLimit(2)
                Spacer()
                CircleButton(icon: room.isPlaying ? "pause.fill" : "play.fill", filled: true) {
                    send(room.isPlaying ? .pause : .play)
                }
            }
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(artwork?.color ?? Theme.card, in: RoundedRectangle(cornerRadius: 36))
        .task(id: room.currentTrack?.sourceId) {
            artwork = nil
            if let videoId = room.currentTrack?.sourceId {
                artwork = await Artwork.load(videoId)
            }
        }
        .onTapGesture {
            if room.currentTrack != nil { showPlayer = true }
        }
        .fullScreenCover(isPresented: $showPlayer) {
            PlayerView(room: room, player: player, send: send)
        }
    }
}

#Preview {
    RoomView(
        name: "Sam",
        room: RoomState(
            roomCode: "ABCDE",
            queue: [Track(uniqueId: "AAA", source: "youtube", sourceId: "Cz200209hOs",
                          title: "white keys", duration: 144)],
            serverTime: 0, anchorTime: 0, timeElapsed: 0,
            isPlaying: false, currentTrack: nil, listenerCount: 2),
        player: RoomPlayer(),
        errorMessage: nil,
        send: { _ in },
        leave: {}
    )
    .preferredColorScheme(.dark)
}
