import SwiftUI

struct QueueView: View {
    let tracks: [Track]
    let send: (RoomAction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Up next").font(.headline)
                Spacer()
                Button("Skip song") { send(.skip) }
            }

            if tracks.isEmpty {
                Text("The queue is empty. Add a link below.")
                    .foregroundStyle(.secondary)
            }

            ForEach(tracks) { track in
                HStack(spacing: 12) {
                    Thumbnail(videoId: track.sourceId)
                        .frame(width: 64, height: 64)
                        .clipShape(RoundedRectangle(cornerRadius: 16))

                    Text(track.title).lineLimit(2)
                    Spacer()

                    CircleButton(icon: "xmark") {
                        send(.remove(trackId: track.uniqueId))
                    }
                }
                .padding(10)
                .background(Theme.card, in: RoundedRectangle(cornerRadius: 24))
            }
        }
    }
}
