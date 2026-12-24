import Foundation

/// Completely legal, open-source / public test streams (Apple BipBop, Mux, Blender Foundation)
/// paired with rich realistic EPG schedule data for first-run preview and CI screenshots.
enum SampleData {
    static let demoPlaylistID = UUID(uuidString: "00000000-0000-4000-8000-000000000001")!

    private static let appleBipBop = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/img_bipbop_adv_example_fmp4/master.m3u8")!
    private static let muxTest = URL(string: "https://test-streams.mux.dev/x36xhzz/x36xhzz.m3u8")!
    private static let tearsOfSteel = URL(string: "https://demo.unified-streaming.com/k8s/features/stable/video/tears-of-steel/tears-of-steel.ism/.m3u8")!
    private static let appleBasic = URL(string: "https://devstreaming-cdn.apple.com/videos/streaming/examples/bipbop_16x9/bipbop_16x9_variant.m3u8")!

    static func buildDemoPlaylist() -> Playlist {
        Playlist(
            id: demoPlaylistID,
            name: "Lumen Demo Pack",
            sourceType: .demo,
            urlString: "bundled://lumen-demo",
            epgURLString: nil,
            isEnabled: true,
            channelCount: buildDemoChannels().count,
            vodCount: buildDemoVOD().count,
            groupCount: 6,
            lastUpdated: Date(),
            autoRefreshHours: nil
        )
    }

    static func buildDemoChannels() -> [Channel] {
        let specs: [(String, String, String, Int, URL, Int?)] = [
            ("Lumen 4K Cinema", "Movies", "lumen.cinema.4k", 101, muxTest, 3),
            ("Prism News 24", "News", "prism.news.24", 102, appleBipBop, 7),
            ("Apex Sports Live", "Sports", "apex.sports.1", 103, tearsOfSteel, 7),
            ("Horizon Nature", "Documentary", "horizon.nature", 104, appleBasic, 3),
            ("Nova Sci-Fi", "Entertainment", "nova.scifi", 105, tearsOfSteel, nil),
            ("Metro Music TV", "Music", "metro.music", 106, muxTest, nil),
            ("Global Pulse", "News", "global.pulse", 107, appleBipBop, 3),
            ("Velocity Motorsport", "Sports", "velocity.motor", 108, tearsOfSteel, 5),
            ("Atelier Classics", "Movies", "atelier.classic", 109, muxTest, nil),
            ("Cosmos Discovery", "Documentary", "cosmos.disc", 110, appleBasic, 3),
            ("Orbit Comedy", "Entertainment", "orbit.comedy", 111, appleBipBop, nil),
            ("Lo-Fi Lounge", "Music", "lofi.lounge", 112, muxTest, nil),
            ("Summit Outdoors", "Sports", "summit.outdoor", 113, appleBasic, nil),
            ("Byte Tech Network", "News", "byte.tech", 114, appleBipBop, 3),
            ("Indie Frame", "Movies", "indie.frame", 115, tearsOfSteel, nil),
            ("Deep Ocean 4K", "Documentary", "deep.ocean", 116, muxTest, nil)
        ]

        return specs.map { name, group, tvgID, number, url, catchupDays in
            Channel(
                id: "\(demoPlaylistID.uuidString)::\(tvgID)",
                playlistID: demoPlaylistID,
                name: name,
                groupTitle: group,
                streamURL: url,
                logoURL: nil,
                tvgID: tvgID,
                tvgName: name,
                channelNumber: number,
                catchupType: catchupDays != nil ? "default" : nil,
                catchupDays: catchupDays,
                isAdult: false,
                isDemo: true
            )
        }
    }

    static func buildDemoVOD() -> [VODItem] {
        [
            VODItem(
                id: "demo-vod-1",
                playlistID: demoPlaylistID,
                kind: .movie,
                title: "Big Buck Bunny",
                groupTitle: "Animation",
                streamURL: muxTest,
                plot: "An open-source animated short from the Blender Foundation, mastered for adaptive HLS playback.",
                year: "2008",
                rating: 8.1,
                durationMinutes: 10,
                containerExtension: "m3u8"
            ),
            VODItem(
                id: "demo-vod-2",
                playlistID: demoPlaylistID,
                kind: .movie,
                title: "Tears of Steel",
                groupTitle: "Sci-Fi",
                streamURL: tearsOfSteel,
                plot: "A group of warriors and scientists gather at the Oude Kerk in Amsterdam to stage a crucial event from the past.",
                year: "2012",
                rating: 7.4,
                durationMinutes: 12,
                containerExtension: "m3u8"
            ),
            VODItem(
                id: "demo-vod-3",
                playlistID: demoPlaylistID,
                kind: .movie,
                title: "HLS Reference Reel",
                groupTitle: "Test Streams",
                streamURL: appleBipBop,
                plot: "Apple's fMP4 adaptive bitrate reference stream with multiple audio tracks and closed captions.",
                year: "2026",
                rating: 9.0,
                durationMinutes: 30,
                containerExtension: "m3u8"
            )
        ]
    }

    static func buildDemoEPG(anchor: Date = Date()) -> [String: [EPGProgram]] {
        let cal = Calendar.current
        // Round down to the nearest half hour so guide always looks crisp around "now"
        let comps = cal.dateComponents([.year, .month, .day, .hour, .minute], from: anchor)
        let roundedMinute = ((comps.minute ?? 0) / 30) * 30
        var baseComps = comps
        baseComps.minute = roundedMinute
        baseComps.second = 0
        let base = cal.date(from: baseComps) ?? anchor
        let startOrigin = base.addingTimeInterval(-2 * 3600)

        let catalogs: [String: [(String, String, String, Int)]] = [
            "lumen.cinema.4k": [
                ("Glass Horizon", "Sci-Fi Thriller", "A deep-sea architect uncovers a shimmering signal beneath the Mariana Trench.", 60),
                ("Midnight Expressive", "Drama", "Two strangers share an overnight train across the Alps and trade secrets.", 90),
                ("Solstice", "Mystery", "During the longest day of summer, a coastal town loses contact with the mainland.", 60),
                ("Neon Harbor", "Noir", "A jazz trumpeter becomes the sole witness in a harborfront heist.", 90),
                ("Director's Cut Live", "Talk Show", "Behind-the-scenes conversations with indie cinematographers.", 60)
            ],
            "prism.news.24": [
                ("World Desk Morning", "News", "Breaking global headlines, markets, and live correspondent reports.", 60),
                ("The Tech Briefing", "Technology", "Deep dive into silicon, AI policy, and mobile software ecosystems.", 30),
                ("Global Markets Live", "Finance", "Real-time equity indices, bond yields, and central bank updates.", 60),
                ("Evening Panorama", "News", "Comprehensive coverage of today's top international stories.", 60),
                ("Nightly Analysis", "Commentary", "Panelists unpack geopolitical shifts and science breakthroughs.", 60)
            ],
            "apex.sports.1": [
                ("Pre-Match Studio", "Sports", "Tactical breakdowns and starting lineups ahead of kickoff.", 45),
                ("European Cup Live", "Football", "Live group-stage match coverage in crisp 60fps.", 105),
                ("Post-Match Wrap", "Sports", "Highlights, manager interviews, and fan reactions.", 45),
                ("Court Side Daily", "Basketball", "Top plays and trade rumors from around the league.", 60),
                ("Classic Finals Replay", "Sports", "Relive the dramatic overtime thriller from last season.", 90)
            ],
            "horizon.nature": [
                ("Tidal Forests", "Nature", "Exploring kelp cathedrals along the Pacific Northwest coast.", 60),
                ("Highland Winds", "Wildlife", "Follow golden eagles gliding above volcanic plateaus.", 60),
                ("Monsoon Skies", "Documentary", "How seasonal storms reshape ecosystems across South Asia.", 60),
                ("Arctic Dawn", "Nature", "First light returns to Svalbard after four months of polar night.", 90)
            ],
            "nova.scifi": [
                ("Orbital Dock 9", "Sci-Fi", "A salvage crew intercepts a derelict probe carrying impossible telemetry.", 60),
                ("Quantum Drift", "Series", "Episode 4: The station's clock drifts out of sync with Earth.", 60),
                ("Starlight Anthology", "Sci-Fi", "Short speculative tales of future cities and spaceflight.", 60),
                ("Chronos Protocol", "Thriller", "An engineer races to patch a temporal loop before dawn.", 90)
            ],
            "metro.music": [
                ("Ambient Sunrise", "Music", "Curated electronic soundscapes for morning focus.", 60),
                ("Live From Studio B", "Concert", "Intimate acoustic sessions with emerging indie artists.", 60),
                ("Top 40 Countdown", "Charts", "This week's biggest global tracks and music videos.", 90),
                ("Vinyl Classics", "Music", "Iconic albums revisited track by track.", 60)
            ],
            "global.pulse": [
                ("Continental Report", "News", "On-the-ground dispatches from five continents.", 60),
                ("Climate Watch", "Environment", "Data-driven reporting on oceans, grids, and restoration.", 60),
                ("Diplomatic Wire", "Politics", "Summit coverage and treaty negotiations live.", 60),
                ("Pulse Tonight", "News", "Roundup of culture, technology, and global affairs.", 90)
            ],
            "velocity.motor": [
                ("Trackside Warmup", "Motorsport", "Tire strategy, telemetry, and pit lane updates.", 60),
                ("Grand Prix Qualifying", "Motorsport", "Knockout qualifying sessions from Silverstone.", 90),
                ("Aero Lab", "Engineering", "How ground-effect diffusers generate cornering grip.", 60),
                ("Endurance Highlights", "Motorsport", "Best moments from the 24-hour race.", 60)
            ]
        ]

        var result: [String: [EPGProgram]] = [:]
        for channel in buildDemoChannels() {
            guard let key = channel.tvgID else { continue }
            let templates = catalogs[key] ?? [
                ("\(channel.name) Live", channel.groupTitle, "Continuous live broadcast featuring curated programming.", 60),
                ("Feature Presentation", channel.groupTitle, "Hand-picked showcase streaming in adaptive HD.", 90),
                ("Prime Showcase", channel.groupTitle, "Evening highlights and special live segments.", 60),
                ("Late Session", channel.groupTitle, "Overnight replay and uncut studio sets.", 90)
            ]

            var cursor = startOrigin
            var programs: [EPGProgram] = []
            var idx = 0
            while cursor < anchor.addingTimeInterval(14 * 3600) {
                let tpl = templates[idx % templates.count]
                let stop = cursor.addingTimeInterval(TimeInterval(tpl.3 * 60))
                programs.append(
                    EPGProgram(
                        channelKey: key,
                        title: tpl.0,
                        subtitle: tpl.1,
                        descriptionText: tpl.2,
                        category: tpl.1,
                        episodeNum: idx % 2 == 0 ? "S2 • E\(idx + 1)" : nil,
                        start: cursor,
                        stop: stop,
                        rating: idx % 3 == 0 ? "TV-PG" : "TV-14"
                    )
                )
                cursor = stop
                idx += 1
            }
            result[key] = programs
        }
        return result
    }
}
