import SwiftUI

struct CircleButton: View {
    let icon: String
    var filled = false
    let action: () -> Void

    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button(action: action) {
            Image(systemName: icon)
                .font(.title3)
                .frame(width: 48, height: 48)
                .background(filled ? Theme.accent : Color.white.opacity(0.12), in: Circle())
                .foregroundStyle(filled ? .black : .white)
                .opacity(isEnabled ? 1 : 0.4)
        }
    }
}

struct Thumbnail: View {
    let videoId: String?

    var body: some View {
        Theme.card
            .overlay {
                if let videoId,
                   let url = URL(string: "https://img.youtube.com/vi/\(videoId)/mqdefault.jpg") {
                    AsyncImage(url: url) { image in
                        image.resizable().scaledToFill()
                    } placeholder: {
                        ProgressView()
                    }
                }
            }
            .clipped()
    }
}
