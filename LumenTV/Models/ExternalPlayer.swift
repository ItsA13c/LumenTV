import Foundation

enum ExternalPlayer: String, Codable, CaseIterable, Identifiable, Sendable {
    case builtIn = "Built-in (AVPlayer)"
    case vlc = "VLC"
    case infuse = "Infuse"
    case outplayer = "Outplayer"
    case vidHub = "VidHub"
    case safari = "Safari"

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .builtIn: return "play.tv"
        case .vlc: return "cone.fill"
        case .infuse: return "flame.fill"
        case .outplayer: return "play.square.stack"
        case .vidHub: return "sparkles.rectangle.stack"
        case .safari: return "safari"
        }
    }

    var shortName: String {
        switch self {
        case .builtIn: return "Built-in"
        case .vlc: return "VLC"
        case .infuse: return "Infuse"
        case .outplayer: return "Outplayer"
        case .vidHub: return "VidHub"
        case .safari: return "Safari"
        }
    }

    func buildURL(for streamURL: URL, title: String? = nil) -> URL? {
        let encoded = streamURL.absoluteString.addingPercentEncoding(withAllowedCharacters: .urlQueryAllowed) ?? streamURL.absoluteString
        let encodedStrict = streamURL.absoluteString.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? encoded

        switch self {
        case .builtIn:
            return streamURL
        case .vlc:
            var components = URLComponents(string: "vlc-x-callback://x-callback-url/stream")
            var items = [URLQueryItem(name: "url", value: streamURL.absoluteString)]
            if let title, !title.isEmpty {
                items.append(URLQueryItem(name: "title", value: title))
            }
            components?.queryItems = items
            return components?.url ?? URL(string: "vlc://\(encoded)")
        case .infuse:
            return URL(string: "infuse://x-callback-url/play?url=\(encodedStrict)")
        case .outplayer:
            return URL(string: "outplayer://\(streamURL.absoluteString)")
        case .vidHub:
            return URL(string: "open-vidhub://x-callback-url/open?url=\(encodedStrict)")
        case .safari:
            return streamURL
        }
    }
}
