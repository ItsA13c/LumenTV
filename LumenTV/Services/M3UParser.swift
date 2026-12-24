import Foundation

struct M3UParseResult: Sendable {
    var channels: [Channel]
    var epgURLs: [URL]
    var refreshHours: Int?
}

enum M3UParser {
    /// Parses M3U / M3U8 playlist text including EXTINF attributes, EXTGRP,
    /// EXTVLCOPT headers, pipe headers (`url|User-Agent=...&Referer=...`), and header EPG URLs.
    static func parse(content: String, playlistID: UUID) -> M3UParseResult {
        var channels: [Channel] = []
        var epgURLs: [URL] = []
        var refreshHours: Int?

        // Pending metadata for the next stream URL line
        var pendingName: String?
        var pendingAttrs: [String: String] = [:]
        var pendingGroup: String?
        var pendingHeaders: [String: String] = [:]
        var pendingUserAgent: String?
        var pendingReferrer: String?
        var autoNumber = 1

        let normalized = content.replacingOccurrences(of: "\r\n", with: "\n").replacingOccurrences(of: "\r", with: "\n")
        for rawLine in normalized.split(separator: "\n", omittingEmptySubsequences: true) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            if line.hasPrefix("#EXTM3U") {
                let attrs = parseAttributes(from: String(line.dropFirst(7)))
                for key in ["url-tvg", "x-tvg-url", "tvg-url"] {
                    if let val = attrs[key] {
                        for part in val.split(separator: ",") {
                            if let url = URL(string: part.trimmingCharacters(in: .whitespacesAndNewlines)),
                               let scheme = url.scheme?.lowercased(), scheme == "http" || scheme == "https" {
                                epgURLs.append(url)
                            }
                        }
                    }
                }
                if let refStr = attrs["refresh"], let hours = Int(refStr) {
                    refreshHours = hours
                }
                continue
            }

            if line.hasPrefix("#EXTINF:") {
                pendingAttrs = [:]
                pendingGroup = nil
                pendingHeaders = [:]
                pendingUserAgent = nil
                pendingReferrer = nil

                let body = String(line.dropFirst(8))
                let (headerPart, displayName) = splitExtInf(body)
                pendingAttrs = parseAttributes(from: headerPart)
                pendingName = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
                continue
            }

            if line.hasPrefix("#EXTGRP:") {
                let grp = String(line.dropFirst(8)).trimmingCharacters(in: .whitespacesAndNewlines)
                if !grp.isEmpty {
                    pendingGroup = grp
                }
                continue
            }

            if line.hasPrefix("#EXTVLCOPT:") {
                let opt = String(line.dropFirst(11)).trimmingCharacters(in: .whitespacesAndNewlines)
                if let eq = opt.firstIndex(of: "=") {
                    let key = opt[..<eq].trimmingCharacters(in: .whitespaces).lowercased()
                    let val = opt[opt.index(after: eq)...].trimmingCharacters(in: .whitespaces)
                    switch key {
                    case "http-user-agent":
                        pendingUserAgent = val
                        pendingHeaders["User-Agent"] = val
                    case "http-referrer", "http-referer":
                        pendingReferrer = val
                        pendingHeaders["Referer"] = val
                    default:
                        break
                    }
                }
                continue
            }

            if line.hasPrefix("#KODIPROP:") {
                // Skip Kodi DRM props gracefully while preserving the channel entry
                continue
            }

            if line.hasPrefix("#") {
                continue
            }

            // Stream URL line (supports `url|User-Agent=...&Referer=...`)
            let (cleanURLString, pipeHeaders) = splitPipeHeaders(from: line)
            guard let url = URL(string: cleanURLString),
                  let scheme = url.scheme?.lowercased(),
                  ["http", "https", "rtsp", "rtmp", "udp", "rtp"].contains(scheme) else {
                pendingName = nil
                pendingAttrs = [:]
                continue
            }

            var headers = pendingHeaders
            for (k, v) in pipeHeaders {
                headers[k] = v
            }

            let resolvedName = pendingName?.nilIfEmpty
                ?? pendingAttrs["tvg-name"]?.nilIfEmpty
                ?? url.lastPathComponent.nilIfEmpty
                ?? "Channel \(autoNumber)"

            let group = pendingAttrs["group-title"]?.nilIfEmpty
                ?? pendingGroup?.nilIfEmpty
                ?? "Uncategorized"

            let logoURL = pendingAttrs["tvg-logo"].flatMap { URL(string: $0) }
            let channelNumber = pendingAttrs["tvg-chno"].flatMap { Int($0) } ?? autoNumber
            autoNumber += 1

            let ua = pendingUserAgent ?? pendingAttrs["user-agent"] ?? pipeHeaders["User-Agent"]
            let ref = pendingReferrer ?? pendingAttrs["http-referrer"] ?? pendingAttrs["http-referer"] ?? pipeHeaders["Referer"]

            let channel = Channel(
                playlistID: playlistID,
                name: resolvedName,
                groupTitle: group,
                streamURL: url,
                logoURL: logoURL,
                tvgID: pendingAttrs["tvg-id"],
                tvgName: pendingAttrs["tvg-name"],
                channelNumber: channelNumber,
                catchupType: pendingAttrs["catchup"],
                catchupDays: pendingAttrs["catchup-days"].flatMap { Int($0) },
                catchupSource: pendingAttrs["catchup-source"],
                httpHeaders: headers,
                userAgent: ua,
                referrer: ref
            )
            channels.append(channel)

            pendingName = nil
            pendingAttrs = [:]
            pendingGroup = nil
            pendingHeaders = [:]
            pendingUserAgent = nil
            pendingReferrer = nil
        }

        // Deduplicate EPG URLs while keeping order
        var seenEPG = Set<String>()
        let uniqueEPG = epgURLs.filter { seenEPG.insert($0.absoluteString).inserted }
        return M3UParseResult(channels: channels, epgURLs: uniqueEPG, refreshHours: refreshHours)
    }

    /// Splits an `#EXTINF:` body into its attribute header and trailing display name,
    /// properly ignoring commas inside quoted attribute values.
    static func splitExtInf(_ body: String) -> (attributes: String, title: String) {
        var inQuotes = false
        var lastCommaIndex: String.Index?
        var idx = body.startIndex

        while idx < body.endIndex {
            let ch = body[idx]
            if ch == "\"" {
                inQuotes.toggle()
            } else if ch == "," && !inQuotes {
                lastCommaIndex = idx
                // Usually the first unquoted comma terminates the EXTINF header.
                // However, some playlists have no quotes around duration before comma.
                break
            }
            idx = body.index(after: idx)
        }

        guard let comma = lastCommaIndex else {
            return (body, "")
        }
        let attrPart = String(body[..<comma])
        let titlePart = String(body[body.index(after: comma)...])
        return (attrPart, titlePart)
    }

    /// Extracts key="value" (and key='value' or key=token) pairs case-insensitively.
    static func parseAttributes(from text: String) -> [String: String] {
        var result: [String: String] = [:]
        var i = text.startIndex

        while i < text.endIndex {
            while i < text.endIndex && (text[i].isWhitespace || text[i] == ",") {
                i = text.index(after: i)
            }
            if i >= text.endIndex { break }

            let keyStart = i
            while i < text.endIndex && text[i] != "=" && !text[i].isWhitespace {
                i = text.index(after: i)
            }
            let key = text[keyStart..<i].trimmingCharacters(in: .whitespaces).lowercased()

            if i >= text.endIndex || text[i] != "=" {
                continue
            }
            i = text.index(after: i) // skip '='

            if i >= text.endIndex { break }

            let value: String
            if text[i] == "\"" || text[i] == "'" {
                let quote = text[i]
                i = text.index(after: i)
                let valStart = i
                while i < text.endIndex && text[i] != quote {
                    i = text.index(after: i)
                }
                value = String(text[valStart..<i])
                if i < text.endIndex {
                    i = text.index(after: i)
                }
            } else {
                let valStart = i
                while i < text.endIndex && !text[i].isWhitespace {
                    i = text.index(after: i)
                }
                value = String(text[valStart..<i])
            }

            if !key.isEmpty && !value.isEmpty {
                result[key] = value
            }
        }

        return result
    }

    /// Splits Kodi/IPTV pipe-style HTTP header overrides (`http://host/stream.m3u8|User-Agent=Foo&Referer=http://bar`).
    static func splitPipeHeaders(from line: String) -> (urlString: String, headers: [String: String]) {
        guard let pipeIdx = line.firstIndex(of: "|") else {
            return (line, [:])
        }
        let urlPart = String(line[..<pipeIdx]).trimmingCharacters(in: .whitespaces)
        let headerPart = String(line[line.index(after: pipeIdx)...])
        var headers: [String: String] = [:]

        for pair in headerPart.split(separator: "&") {
            let parts = pair.split(separator: "=", maxSplits: 1)
            guard parts.count == 2 else { continue }
            let rawKey = String(parts[0]).trimmingCharacters(in: .whitespaces)
            let rawVal = String(parts[1]).trimmingCharacters(in: .whitespaces)
            let decodedVal = rawVal.removingPercentEncoding ?? rawVal
            switch rawKey.lowercased() {
            case "user-agent":
                headers["User-Agent"] = decodedVal
            case "referer", "referrer":
                headers["Referer"] = decodedVal
            case "origin":
                headers["Origin"] = decodedVal
            case "cookie":
                headers["Cookie"] = decodedVal
            default:
                headers[rawKey] = decodedVal
            }
        }

        return (urlPart, headers)
    }
}
