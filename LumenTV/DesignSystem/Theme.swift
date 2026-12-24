import SwiftUI

enum LumenPalette {
    /// Deterministic rich jewel/gradient pair derived from a channel name or group
    static func gradient(for seed: String) -> [Color] {
        let palettes: [[Color]] = [
            [Color(red: 0.08, green: 0.42, blue: 0.78), Color(red: 0.14, green: 0.78, blue: 0.92)],
            [Color(red: 0.36, green: 0.20, blue: 0.84), Color(red: 0.72, green: 0.32, blue: 0.96)],
            [Color(red: 0.06, green: 0.56, blue: 0.52), Color(red: 0.22, green: 0.88, blue: 0.68)],
            [Color(red: 0.86, green: 0.32, blue: 0.18), Color(red: 0.98, green: 0.68, blue: 0.22)],
            [Color(red: 0.78, green: 0.18, blue: 0.46), Color(red: 0.98, green: 0.40, blue: 0.60)],
            [Color(red: 0.16, green: 0.26, blue: 0.58), Color(red: 0.32, green: 0.58, blue: 0.98)],
            [Color(red: 0.20, green: 0.52, blue: 0.34), Color(red: 0.52, green: 0.84, blue: 0.42)],
            [Color(red: 0.54, green: 0.22, blue: 0.56), Color(red: 0.94, green: 0.44, blue: 0.58)]
        ]
        var hash = 0
        for scalar in seed.unicodeScalars {
            hash = (hash &* 31) &+ Int(scalar.value)
        }
        let idx = abs(hash) % palettes.count
        return palettes[idx]
    }
}

struct AmbientBackdrop: View {
    let accent: AccentTheme
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        ZStack {
            (colorScheme == .dark ? Color(red: 0.035, green: 0.045, blue: 0.075) : Color(red: 0.95, green: 0.96, blue: 0.99))
                .ignoresSafeArea()

            GeometryReader { geo in
                Circle()
                    .fill(accent.color.opacity(colorScheme == .dark ? 0.22 : 0.16))
                    .frame(width: geo.size.width * 0.95)
                    .blur(radius: 90)
                    .offset(x: -geo.size.width * 0.28, y: -geo.size.height * 0.18)

                Circle()
                    .fill(accent.secondaryColor.opacity(colorScheme == .dark ? 0.18 : 0.12))
                    .frame(width: geo.size.width * 0.85)
                    .blur(radius: 95)
                    .offset(x: geo.size.width * 0.36, y: geo.size.height * 0.22)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
    }
}
