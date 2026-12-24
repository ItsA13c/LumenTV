import SwiftUI

struct ChannelLogoView: View {
    let channel: Channel
    var size: CGFloat = 48
    var cornerRadius: CGFloat = 12

    @State private var loadedImage: UIImage?

    var body: some View {
        ZStack {
            if let loadedImage {
                Color.black.opacity(0.25)
                Image(uiImage: loadedImage)
                    .resizable()
                    .aspectRatio(contentMode: .fit)
                    .padding(size * 0.10)
            } else {
                let colors = LumenPalette.gradient(for: channel.name)
                LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing)
                Text(channel.monogram)
                    .font(.system(size: size * 0.34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                    .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
            }
        }
        .frame(width: size, height: size)
        .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.22), lineWidth: 0.75)
        )
        .task(id: channel.logoURL) {
            guard let url = channel.logoURL else {
                loadedImage = nil
                return
            }
            loadedImage = await ImageCache.shared.image(for: url)
        }
    }
}
