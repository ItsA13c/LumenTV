import Foundation

struct XMLTVParseResult: Sendable {
    var programsByChannel: [String: [EPGProgram]]
    var channelDisplayNames: [String: String]
}

final class XMLTVParser: NSObject, XMLParserDelegate {
    private var programsByChannel: [String: [EPGProgram]] = [:]
    private var channelDisplayNames: [String: String] = [:]

    private var currentElement = ""
    private var currentText = ""

    private var currentChannelID: String?
    private var currentProgChannel: String?
    private var currentProgStart: Date?
    private var currentProgStop: Date?
    private var currentProgTitle = ""
    private var currentProgSubtitle = ""
    private var currentProgDesc = ""
    private var currentProgCategory = ""
    private var currentProgEpisode = ""
    private var currentProgRating = ""
    private var currentProgIcon: URL?
    private var insideRating = false

    private let windowStart: Date?
    private let windowEnd: Date?

    init(windowStart: Date? = nil, windowEnd: Date? = nil) {
        self.windowStart = windowStart
        self.windowEnd = windowEnd
    }

    static func parse(
        data: Data,
        windowStart: Date? = Date().addingTimeInterval(-6 * 3600),
        windowEnd: Date? = Date().addingTimeInterval(48 * 3600)
    ) throws -> XMLTVParseResult {
        let xmlData = try GzipHelper.gunzip(data)
        let delegate = XMLTVParser(windowStart: windowStart, windowEnd: windowEnd)
        let parser = XMLParser(data: xmlData)
        parser.delegate = delegate
        parser.shouldResolveExternalEntities = false
        guard parser.parse() else {
            if let error = parser.parserError {
                throw error
            }
            throw NSError(domain: "XMLTVParser", code: -1, userInfo: [NSLocalizedDescriptionKey: "Unable to parse XMLTV feed."])
        }

        // Sort each channel's programs chronologically
        for (key, list) in delegate.programsByChannel {
            delegate.programsByChannel[key] = list.sorted { $0.start < $1.start }
        }

        return XMLTVParseResult(
            programsByChannel: delegate.programsByChannel,
            channelDisplayNames: delegate.channelDisplayNames
        )
    }

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String] = [:]
    ) {
        currentElement = elementName
        currentText = ""

        switch elementName {
        case "channel":
            currentChannelID = attributeDict["id"]
        case "programme":
            currentProgChannel = attributeDict["channel"]
            currentProgStart = attributeDict["start"].flatMap { Self.parseXMLTVDate($0) }
            currentProgStop = attributeDict["stop"].flatMap { Self.parseXMLTVDate($0) }
            currentProgTitle = ""
            currentProgSubtitle = ""
            currentProgDesc = ""
            currentProgCategory = ""
            currentProgEpisode = ""
            currentProgRating = ""
            currentProgIcon = nil
            insideRating = false
        case "icon":
            if currentProgChannel != nil, let src = attributeDict["src"] {
                currentProgIcon = URL(string: src)
            }
        case "rating":
            insideRating = true
        default:
            break
        }
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        currentText += string
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        let trimmed = currentText.trimmingCharacters(in: .whitespacesAndNewlines)

        switch elementName {
        case "display-name":
            if let id = currentChannelID, !trimmed.isEmpty, channelDisplayNames[id] == nil {
                channelDisplayNames[id] = trimmed
            }
        case "channel":
            currentChannelID = nil
        case "title":
            if currentProgChannel != nil && currentProgTitle.isEmpty {
                currentProgTitle = trimmed
            }
        case "sub-title":
            if currentProgChannel != nil && currentProgSubtitle.isEmpty {
                currentProgSubtitle = trimmed
            }
        case "desc":
            if currentProgChannel != nil && currentProgDesc.isEmpty {
                currentProgDesc = trimmed
            }
        case "category":
            if currentProgChannel != nil && currentProgCategory.isEmpty {
                currentProgCategory = trimmed
            }
        case "episode-num":
            if currentProgChannel != nil && currentProgEpisode.isEmpty {
                currentProgEpisode = trimmed
            }
        case "value":
            if insideRating && currentProgRating.isEmpty {
                currentProgRating = trimmed
            }
        case "rating":
            insideRating = false
        case "programme":
            if let channelKey = currentProgChannel,
               let start = currentProgStart,
               let stop = currentProgStop ?? Optional(start.addingTimeInterval(3600)),
               !currentProgTitle.isEmpty {
                let inWindow: Bool = {
                    if let ws = windowStart, stop < ws { return false }
                    if let we = windowEnd, start > we { return false }
                    return true
                }()
                if inWindow {
                    let program = EPGProgram(
                        channelKey: channelKey,
                        title: currentProgTitle,
                        subtitle: currentProgSubtitle.nilIfEmpty,
                        descriptionText: currentProgDesc.nilIfEmpty,
                        category: currentProgCategory.nilIfEmpty,
                        episodeNum: currentProgEpisode.nilIfEmpty,
                        iconURL: currentProgIcon,
                        start: start,
                        stop: stop,
                        rating: currentProgRating.nilIfEmpty
                    )
                    programsByChannel[channelKey, default: []].append(program)
                }
            }
            currentProgChannel = nil
            currentProgStart = nil
            currentProgStop = nil
        default:
            break
        }

        currentText = ""
    }

    /// Parses XMLTV timestamps like `20261224180000 +0000`, `20261224180000 -0500`, or `20261224180000`.
    static func parseXMLTVDate(_ raw: String) -> Date? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 12 else { return nil }

        let parts = trimmed.split(separator: " ")
        let digits = String(parts[0])
        let tzString = parts.count > 1 ? String(parts[1]) : "+0000"

        guard digits.count >= 12 else { return nil }
        let paddedDigits = digits.count == 12 ? digits + "00" : String(digits.prefix(14))

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.dateFormat = "yyyyMMddHHmmssZ"
        if let date = formatter.date(from: paddedDigits + tzString) {
            return date
        }

        // Fallback without timezone (assume UTC)
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "yyyyMMddHHmmss"
        return formatter.date(from: paddedDigits)
    }
}
