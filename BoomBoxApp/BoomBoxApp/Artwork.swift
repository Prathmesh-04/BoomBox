import SwiftUI

/// A video's picture, plus a background colour taken from it.
struct Artwork {
    let image: UIImage
    let color: Color

    private static var cache: [String: Artwork] = [:]

    static func load(_ videoId: String) async -> Artwork? {
        if let saved = cache[videoId] { return saved }

        // Sharpest first. Not every video has it, so fall back to a smaller one.
        for size in ["maxresdefault", "mqdefault"] {
            guard let url = URL(string: "https://img.youtube.com/vi/\(videoId)/\(size).jpg"),
                  let (data, response) = try? await URLSession.shared.data(from: url),
                  (response as? HTTPURLResponse)?.statusCode == 200,
                  let image = UIImage(data: data) else { continue }

            let artwork = Artwork(image: image, color: averageColor(of: image))
            cache[videoId] = artwork
            return artwork
        }
        return nil
    }

    /// Shrinks the picture to a single pixel, which averages all its colours.
    private static func averageColor(of image: UIImage) -> Color {
        var pixel: [UInt8] = [0, 0, 0, 0]
        guard let cgImage = image.cgImage,
              let context = CGContext(data: &pixel, width: 1, height: 1,
                                      bitsPerComponent: 8, bytesPerRow: 4,
                                      space: CGColorSpaceCreateDeviceRGB(),
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        else { return Theme.card }

        context.draw(cgImage, in: CGRect(x: 0, y: 0, width: 1, height: 1))

        // Darkened so that white text stays readable on top.
        let shade = 0.6 / 255
        return Color(red: Double(pixel[0]) * shade,
                     green: Double(pixel[1]) * shade,
                     blue: Double(pixel[2]) * shade)
    }
}

/// A square album cover. It is never stretched wider than the space it is given.
struct CoverArt: View {
    let artwork: Artwork?

    var body: some View {
        Color.white.opacity(0.08)
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                if let artwork {
                    Image(uiImage: artwork.image)
                        .resizable()
                        .scaledToFill()
                } else {
                    Image(systemName: "music.note")
                        .font(.largeTitle)
                        .foregroundStyle(.secondary)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 16))
            .shadow(color: .black.opacity(0.4), radius: 20, y: 10)
    }
}
