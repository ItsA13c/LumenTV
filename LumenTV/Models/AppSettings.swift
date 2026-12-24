import SwiftUI

enum AppearanceMode: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "System"
    case dark = "Dark"
    case light = "Light"

    var id: String { rawValue }

    var colorScheme: ColorScheme? {
        switch self {
        case .system: return nil
        case .dark: return .dark
        case .light: return .light
        }
    }
}

enum AccentTheme: String, Codable, CaseIterable, Identifiable, Sendable {
    case prismCyan = "Prism Cyan"
    case liquidIndigo = "Liquid Indigo"
    case auroraMint = "Aurora Mint"
    case solarAmber = "Solar Amber"
    case roseQuartz = "Rose Quartz"

    var id: String { rawValue }

    var color: Color {
        switch self {
        case .prismCyan: return Color(red: 0.16, green: 0.80, blue: 0.98)
        case .liquidIndigo: return Color(red: 0.44, green: 0.48, blue: 1.00)
        case .auroraMint: return Color(red: 0.22, green: 0.88, blue: 0.68)
        case .solarAmber: return Color(red: 1.00, green: 0.68, blue: 0.18)
        case .roseQuartz: return Color(red: 0.98, green: 0.36, blue: 0.60)
        }
    }

    var secondaryColor: Color {
        switch self {
        case .prismCyan: return Color(red: 0.32, green: 0.48, blue: 1.00)
        case .liquidIndigo: return Color(red: 0.72, green: 0.38, blue: 1.00)
        case .auroraMint: return Color(red: 0.14, green: 0.68, blue: 0.94)
        case .solarAmber: return Color(red: 0.98, green: 0.38, blue: 0.28)
        case .roseQuartz: return Color(red: 0.64, green: 0.36, blue: 0.98)
        }
    }
}

enum ChannelLayoutStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case grid = "Grid"
    case list = "List"

    var id: String { rawValue }
}

enum ChannelSortOrder: String, Codable, CaseIterable, Identifiable, Sendable {
    case playlist = "Default"
    case nameAZ = "Name A–Z"
    case nameZA = "Name Z–A"
    case number = "Channel #"
    case favoritesFirst = "Favorites First"

    var id: String { rawValue }
}

enum VideoAspectPreference: String, Codable, CaseIterable, Identifiable, Sendable {
    case fit = "Fit"
    case fill = "Fill"
    case stretch = "Stretch"

    var id: String { rawValue }
}

struct AppSettings: Codable, Equatable, Sendable {
    var appearance: AppearanceMode = .dark
    var accentTheme: AccentTheme = .prismCyan
    var channelLayout: ChannelLayoutStyle = .grid
    var sortOrder: ChannelSortOrder = .playlist
    var preferredPlayer: ExternalPlayer = .builtIn
    var defaultAspect: VideoAspectPreference = .fit
    var customUserAgent: String = "LumenTV/1.0 (iOS 26.0)"
    var autoRetryCount: Int = 3
    var enablePiPAutomatically: Bool = true
    var autoRefreshOnLaunch: Bool = true
    var showChannelNumbers: Bool = true
    var showEPGProgress: Bool = true
    var reminderLeadMinutes: Int = 5
    var parentalControlEnabled: Bool = false
    var hideAdultGroups: Bool = true
    var hasLoadedDemoPromptDismissed: Bool = false
    var compactEPG: Bool = false
    var autoOpenLastChannel: Bool = false
    var lastPlayedChannelID: String?
}
