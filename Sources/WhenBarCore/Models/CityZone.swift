import Foundation

public struct CityZone: Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let identifier: String
    public let city: String
    public let country: String
    public let flag: String
    public var nickname: String?
    public let aliases: [String]

    public init(
        id: String? = nil,
        identifier: String,
        city: String,
        country: String,
        flag: String,
        nickname: String? = nil,
        aliases: [String] = []
    ) {
        self.id = id ?? "\(identifier)#\(city.lowercased())"
        self.identifier = identifier
        self.city = city
        self.country = country
        self.flag = flag
        self.nickname = nickname
        self.aliases = aliases
    }

    public var timeZone: TimeZone {
        TimeZone(identifier: identifier) ?? .current
    }

    public var displayTitle: String {
        if let nick = nickname?.trimmingCharacters(in: .whitespacesAndNewlines), !nick.isEmpty {
            return "\(nick) · \(city)"
        }
        return city
    }

    public var searchBlob: String {
        ([city, country, identifier, nickname ?? ""] + aliases)
            .joined(separator: " ")
            .lowercased()
    }
}

public struct SeasonalAbbreviationInfo: Sendable, Hashable {
    public let code: String
    public let zoneIdentifier: String
    public let expectsDST: Bool
    public let literalOffsetSeconds: Int
    public let regionLabel: String
}

public enum WorldDirectory {
    /// Curated world cities & regions with everyday names, abbreviations, and country aliases.
    public static let all: [CityZone] = [
        // Home / Asia-Pacific
        CityZone(
            identifier: "Asia/Singapore",
            city: "Singapore",
            country: "Singapore",
            flag: "🇸🇬",
            aliases: ["sg", "sgt", "singapore", "sgp"]
        ),
        CityZone(
            identifier: "Pacific/Auckland",
            city: "Auckland",
            country: "New Zealand",
            flag: "🇳🇿",
            aliases: ["nz", "new zealand", "auckland", "wellington", "christchurch", "nzst", "nzdt", "nzt", "kiwi"]
        ),
        CityZone(
            identifier: "Australia/Sydney",
            city: "Sydney",
            country: "Australia",
            flag: "🇦🇺",
            aliases: ["sydney", "syd", "aest", "aedt", "aet", "australia", "aus", "au", "nsw", "canberra"]
        ),
        CityZone(
            identifier: "Australia/Melbourne",
            city: "Melbourne",
            country: "Australia",
            flag: "🇦🇺",
            aliases: ["melbourne", "melb", "mel", "victoria"]
        ),
        CityZone(
            identifier: "Australia/Brisbane",
            city: "Brisbane",
            country: "Australia",
            flag: "🇦🇺",
            aliases: ["brisbane", "qld", "queensland", "gold coast"]
        ),
        CityZone(
            identifier: "Australia/Adelaide",
            city: "Adelaide",
            country: "Australia",
            flag: "🇦🇺",
            aliases: ["adelaide", "acst", "acdt", "south australia"]
        ),
        CityZone(
            identifier: "Australia/Perth",
            city: "Perth",
            country: "Australia",
            flag: "🇦🇺",
            aliases: ["perth", "awst", "western australia"]
        ),
        CityZone(
            identifier: "Asia/Tokyo",
            city: "Tokyo",
            country: "Japan",
            flag: "🇯🇵",
            aliases: ["tokyo", "japan", "jp", "jst", "osaka", "kyoto"]
        ),
        CityZone(
            identifier: "Asia/Seoul",
            city: "Seoul",
            country: "South Korea",
            flag: "🇰🇷",
            aliases: ["seoul", "korea", "south korea", "kr", "kst"]
        ),
        CityZone(
            identifier: "Asia/Hong_Kong",
            city: "Hong Kong",
            country: "Hong Kong",
            flag: "🇭🇰",
            aliases: ["hk", "hong kong", "hongkong", "hkt"]
        ),
        CityZone(
            identifier: "Asia/Taipei",
            city: "Taipei",
            country: "Taiwan",
            flag: "🇹🇼",
            aliases: ["taipei", "taiwan", "tw"]
        ),
        CityZone(
            identifier: "Asia/Shanghai",
            city: "Shanghai",
            country: "China",
            flag: "🇨🇳",
            aliases: ["shanghai", "beijing", "shenzhen", "china", "cn"]
        ),
        CityZone(
            identifier: "Asia/Manila",
            city: "Manila",
            country: "Philippines",
            flag: "🇵🇭",
            aliases: ["manila", "philippines", "ph", "pht"]
        ),
        CityZone(
            identifier: "Asia/Kuala_Lumpur",
            city: "Kuala Lumpur",
            country: "Malaysia",
            flag: "🇲🇾",
            aliases: ["kl", "kuala lumpur", "malaysia", "my", "myt"]
        ),
        CityZone(
            identifier: "Asia/Bangkok",
            city: "Bangkok",
            country: "Thailand",
            flag: "🇹🇭",
            aliases: ["bangkok", "thailand", "th", "ict"]
        ),
        CityZone(
            identifier: "Asia/Ho_Chi_Minh",
            city: "Ho Chi Minh City",
            country: "Vietnam",
            flag: "🇻🇳",
            aliases: ["vietnam", "vn", "hanoi", "hcmc", "ho chi minh", "saigon"]
        ),
        CityZone(
            identifier: "Asia/Jakarta",
            city: "Jakarta",
            country: "Indonesia",
            flag: "🇮🇩",
            aliases: ["jakarta", "indonesia", "id", "wib"]
        ),
        CityZone(
            identifier: "Asia/Makassar",
            city: "Bali",
            country: "Indonesia",
            flag: "🇮🇩",
            aliases: ["bali", "denpasar", "wita"]
        ),
        CityZone(
            identifier: "Asia/Kolkata",
            city: "Bengaluru",
            country: "India",
            flag: "🇮🇳",
            aliases: ["india", "in", "ist", "bangalore", "bengaluru", "mumbai", "delhi", "new delhi", "hyderabad", "chennai", "pune", "kolkata"]
        ),
        CityZone(
            identifier: "Asia/Kathmandu",
            city: "Kathmandu",
            country: "Nepal",
            flag: "🇳🇵",
            aliases: ["kathmandu", "nepal", "npt"]
        ),
        CityZone(
            identifier: "Asia/Dhaka",
            city: "Dhaka",
            country: "Bangladesh",
            flag: "🇧🇩",
            aliases: ["dhaka", "bangladesh", "bd"]
        ),
        CityZone(
            identifier: "Asia/Karachi",
            city: "Karachi",
            country: "Pakistan",
            flag: "🇵🇰",
            aliases: ["pakistan", "karachi", "lahore", "islamabad", "pkt"]
        ),

        // Middle East & Africa
        CityZone(
            identifier: "Asia/Dubai",
            city: "Dubai",
            country: "UAE",
            flag: "🇦🇪",
            aliases: ["dubai", "uae", "abu dhabi", "gst"]
        ),
        CityZone(
            identifier: "Asia/Riyadh",
            city: "Riyadh",
            country: "Saudi Arabia",
            flag: "🇸🇦",
            aliases: ["riyadh", "saudi", "saudi arabia", "ksa"]
        ),
        CityZone(
            identifier: "Asia/Jerusalem",
            city: "Tel Aviv",
            country: "Israel",
            flag: "🇮🇱",
            aliases: ["tel aviv", "telaviv", "israel", "jerusalem", "idt"]
        ),
        CityZone(
            identifier: "Europe/Istanbul",
            city: "Istanbul",
            country: "Turkey",
            flag: "🇹🇷",
            aliases: ["istanbul", "turkey", "trt"]
        ),
        CityZone(
            identifier: "Africa/Cairo",
            city: "Cairo",
            country: "Egypt",
            flag: "🇪🇬",
            aliases: ["cairo", "egypt"]
        ),
        CityZone(
            identifier: "Africa/Nairobi",
            city: "Nairobi",
            country: "Kenya",
            flag: "🇰🇪",
            aliases: ["nairobi", "kenya", "eat"]
        ),
        CityZone(
            identifier: "Africa/Johannesburg",
            city: "Johannesburg",
            country: "South Africa",
            flag: "🇿🇦",
            aliases: ["johannesburg", "cape town", "south africa", "za", "sast"]
        ),
        CityZone(
            identifier: "Africa/Lagos",
            city: "Lagos",
            country: "Nigeria",
            flag: "🇳🇬",
            aliases: ["lagos", "nigeria", "wat"]
        ),

        // Europe
        CityZone(
            identifier: "Europe/London",
            city: "London",
            country: "United Kingdom",
            flag: "🇬🇧",
            aliases: ["london", "uk", "britain", "england", "gb", "gmt", "bst", "edinburgh", "manchester"]
        ),
        CityZone(
            identifier: "Europe/Dublin",
            city: "Dublin",
            country: "Ireland",
            flag: "🇮🇪",
            aliases: ["dublin", "ireland", "ie"]
        ),
        CityZone(
            identifier: "Europe/Lisbon",
            city: "Lisbon",
            country: "Portugal",
            flag: "🇵🇹",
            aliases: ["lisbon", "portugal", "wet", "west"]
        ),
        CityZone(
            identifier: "Europe/Paris",
            city: "Paris",
            country: "France",
            flag: "🇫🇷",
            aliases: ["paris", "france", "fr", "cet", "cest", "europe", "eu"]
        ),
        CityZone(
            identifier: "Europe/Berlin",
            city: "Berlin",
            country: "Germany",
            flag: "🇩🇪",
            aliases: ["berlin", "germany", "de", "munich", "frankfurt", "hamburg"]
        ),
        CityZone(
            identifier: "Europe/Amsterdam",
            city: "Amsterdam",
            country: "Netherlands",
            flag: "🇳🇱",
            aliases: ["amsterdam", "netherlands", "holland", "nl"]
        ),
        CityZone(
            identifier: "Europe/Zurich",
            city: "Zurich",
            country: "Switzerland",
            flag: "🇨🇭",
            aliases: ["zurich", "switzerland", "geneva", "ch"]
        ),
        CityZone(
            identifier: "Europe/Madrid",
            city: "Madrid",
            country: "Spain",
            flag: "🇪🇸",
            aliases: ["madrid", "barcelona", "spain", "es"]
        ),
        CityZone(
            identifier: "Europe/Rome",
            city: "Rome",
            country: "Italy",
            flag: "🇮🇹",
            aliases: ["rome", "milan", "italy", "it"]
        ),
        CityZone(
            identifier: "Europe/Stockholm",
            city: "Stockholm",
            country: "Sweden",
            flag: "🇸🇪",
            aliases: ["stockholm", "sweden", "se"]
        ),
        CityZone(
            identifier: "Europe/Warsaw",
            city: "Warsaw",
            country: "Poland",
            flag: "🇵🇱",
            aliases: ["warsaw", "poland", "pl"]
        ),
        CityZone(
            identifier: "Europe/Helsinki",
            city: "Helsinki",
            country: "Finland",
            flag: "🇫🇮",
            aliases: ["helsinki", "finland", "eet", "eest"]
        ),
        CityZone(
            identifier: "Europe/Athens",
            city: "Athens",
            country: "Greece",
            flag: "🇬🇷",
            aliases: ["athens", "greece"]
        ),

        // Americas
        CityZone(
            identifier: "America/Los_Angeles",
            city: "San Francisco",
            country: "United States",
            flag: "🇺🇸",
            aliases: ["sf", "san francisco", "la", "los angeles", "seattle", "pacific", "pt", "pst", "pdt", "california", "cali", "bay area", "west coast", "silicon valley", "portland", "san diego"]
        ),
        CityZone(
            identifier: "America/Vancouver",
            city: "Vancouver",
            country: "Canada",
            flag: "🇨🇦",
            aliases: ["vancouver", "bc"]
        ),
        CityZone(
            identifier: "America/Phoenix",
            city: "Phoenix",
            country: "United States",
            flag: "🇺🇸",
            aliases: ["phoenix", "arizona", "az"]
        ),
        CityZone(
            identifier: "America/Denver",
            city: "Denver",
            country: "United States",
            flag: "🇺🇸",
            aliases: ["denver", "colorado", "utah", "salt lake", "mountain", "mt", "mst", "mdt"]
        ),
        CityZone(
            identifier: "America/Chicago",
            city: "Chicago",
            country: "United States",
            flag: "🇺🇸",
            aliases: ["chicago", "austin", "dallas", "houston", "texas", "central", "ct", "cst", "cdt"]
        ),
        CityZone(
            identifier: "America/New_York",
            city: "New York",
            country: "United States",
            flag: "🇺🇸",
            aliases: ["ny", "nyc", "new york", "newyork", "boston", "miami", "dc", "washington", "atlanta", "philadelphia", "eastern", "et", "est", "edt", "east coast", "us", "usa"]
        ),
        CityZone(
            identifier: "America/Toronto",
            city: "Toronto",
            country: "Canada",
            flag: "🇨🇦",
            aliases: ["toronto", "montreal", "ottawa", "canada", "ca"]
        ),
        CityZone(
            identifier: "America/Mexico_City",
            city: "Mexico City",
            country: "Mexico",
            flag: "🇲🇽",
            aliases: ["mexico", "mexico city", "cdmx"]
        ),
        CityZone(
            identifier: "America/Sao_Paulo",
            city: "São Paulo",
            country: "Brazil",
            flag: "🇧🇷",
            aliases: ["sao paulo", "são paulo", "brazil", "rio", "brt", "br"]
        ),
        CityZone(
            identifier: "America/Argentina/Buenos_Aires",
            city: "Buenos Aires",
            country: "Argentina",
            flag: "🇦🇷",
            aliases: ["buenos aires", "argentina", "ar"]
        ),
        CityZone(
            identifier: "Pacific/Honolulu",
            city: "Honolulu",
            country: "United States",
            flag: "🇺🇸",
            aliases: ["hawaii", "honolulu", "hst"]
        ),

        // Universal
        CityZone(
            identifier: "UTC",
            city: "UTC",
            country: "Coordinated Universal Time",
            flag: "🌐",
            aliases: ["utc", "zulu", "z"]
        ),
    ]

    /// Seasonal abbreviations where people frequently write the "wrong" winter/summer letter out of habit.
    /// We map them to their real IANA zone and detect mismatches automatically.
    public static let seasonalAbbreviations: [String: SeasonalAbbreviationInfo] = [
        "pst": SeasonalAbbreviationInfo(code: "PST", zoneIdentifier: "America/Los_Angeles", expectsDST: false, literalOffsetSeconds: -8 * 3600, regionLabel: "US Pacific"),
        "pdt": SeasonalAbbreviationInfo(code: "PDT", zoneIdentifier: "America/Los_Angeles", expectsDST: true, literalOffsetSeconds: -7 * 3600, regionLabel: "US Pacific"),
        "est": SeasonalAbbreviationInfo(code: "EST", zoneIdentifier: "America/New_York", expectsDST: false, literalOffsetSeconds: -5 * 3600, regionLabel: "US Eastern"),
        "edt": SeasonalAbbreviationInfo(code: "EDT", zoneIdentifier: "America/New_York", expectsDST: true, literalOffsetSeconds: -4 * 3600, regionLabel: "US Eastern"),
        "cst": SeasonalAbbreviationInfo(code: "CST", zoneIdentifier: "America/Chicago", expectsDST: false, literalOffsetSeconds: -6 * 3600, regionLabel: "US Central"),
        "cdt": SeasonalAbbreviationInfo(code: "CDT", zoneIdentifier: "America/Chicago", expectsDST: true, literalOffsetSeconds: -5 * 3600, regionLabel: "US Central"),
        "mst": SeasonalAbbreviationInfo(code: "MST", zoneIdentifier: "America/Denver", expectsDST: false, literalOffsetSeconds: -7 * 3600, regionLabel: "US Mountain"),
        "mdt": SeasonalAbbreviationInfo(code: "MDT", zoneIdentifier: "America/Denver", expectsDST: true, literalOffsetSeconds: -6 * 3600, regionLabel: "US Mountain"),
        "gmt": SeasonalAbbreviationInfo(code: "GMT", zoneIdentifier: "Europe/London", expectsDST: false, literalOffsetSeconds: 0, regionLabel: "London / UK"),
        "bst": SeasonalAbbreviationInfo(code: "BST", zoneIdentifier: "Europe/London", expectsDST: true, literalOffsetSeconds: 1 * 3600, regionLabel: "London / UK"),
        "cet": SeasonalAbbreviationInfo(code: "CET", zoneIdentifier: "Europe/Paris", expectsDST: false, literalOffsetSeconds: 1 * 3600, regionLabel: "Central Europe"),
        "cest": SeasonalAbbreviationInfo(code: "CEST", zoneIdentifier: "Europe/Paris", expectsDST: true, literalOffsetSeconds: 2 * 3600, regionLabel: "Central Europe"),
        "eet": SeasonalAbbreviationInfo(code: "EET", zoneIdentifier: "Europe/Helsinki", expectsDST: false, literalOffsetSeconds: 2 * 3600, regionLabel: "Eastern Europe"),
        "eest": SeasonalAbbreviationInfo(code: "EEST", zoneIdentifier: "Europe/Helsinki", expectsDST: true, literalOffsetSeconds: 3 * 3600, regionLabel: "Eastern Europe"),
        "nzst": SeasonalAbbreviationInfo(code: "NZST", zoneIdentifier: "Pacific/Auckland", expectsDST: false, literalOffsetSeconds: 12 * 3600, regionLabel: "New Zealand"),
        "nzdt": SeasonalAbbreviationInfo(code: "NZDT", zoneIdentifier: "Pacific/Auckland", expectsDST: true, literalOffsetSeconds: 13 * 3600, regionLabel: "New Zealand"),
        "aest": SeasonalAbbreviationInfo(code: "AEST", zoneIdentifier: "Australia/Sydney", expectsDST: false, literalOffsetSeconds: 10 * 3600, regionLabel: "Sydney / Melbourne"),
        "aedt": SeasonalAbbreviationInfo(code: "AEDT", zoneIdentifier: "Australia/Sydney", expectsDST: true, literalOffsetSeconds: 11 * 3600, regionLabel: "Sydney / Melbourne"),
        "acst": SeasonalAbbreviationInfo(code: "ACST", zoneIdentifier: "Australia/Adelaide", expectsDST: false, literalOffsetSeconds: 9 * 3600 + 1800, regionLabel: "Adelaide"),
        "acdt": SeasonalAbbreviationInfo(code: "ACDT", zoneIdentifier: "Australia/Adelaide", expectsDST: true, literalOffsetSeconds: 10 * 3600 + 1800, regionLabel: "Adelaide"),
    ]

    public static func defaultPinned(localTimeZone: TimeZone = .current) -> [CityZone] {
        let localId = localTimeZone.identifier
        var result: [CityZone] = []

        if let localMatch = all.first(where: { $0.identifier == localId }) {
            result.append(localMatch)
        } else {
            let cityName = localId.split(separator: "/").last.map { String($0).replacingOccurrences(of: "_", with: " ") } ?? "Local"
            result.append(CityZone(identifier: localId, city: cityName, country: "Local", flag: "📍"))
        }

        let starterIds = [
            "Pacific/Auckland",
            "America/Los_Angeles",
            "America/New_York",
            "Europe/London",
            "Australia/Sydney",
            "Asia/Tokyo"
        ]

        for id in starterIds where id != localId {
            if let match = all.first(where: { $0.identifier == id }) {
                result.append(match)
            }
        }
        return result
    }

    public static func find(
        token raw: String,
        pinnedCities: [CityZone] = []
    ) -> CityZone? {
        let q = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !q.isEmpty else { return nil }

        // 1. Check pinned nicknames first (so "3pm alex" works!)
        if let nickMatch = pinnedCities.first(where: {
            guard let nick = $0.nickname?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(), !nick.isEmpty else {
                return false
            }
            return nick == q
        }) {
            return nickMatch
        }

        // 2. Check exact alias or city/country match in curated list (prioritizing pinned cities if tied)
        let ordered = pinnedCities + all.filter { c in !pinnedCities.contains(where: { $0.id == c.id }) }

        if let exact = ordered.first(where: {
            $0.city.lowercased() == q ||
            $0.country.lowercased() == q ||
            $0.aliases.contains(q)
        }) {
            return exact
        }

        // 3. Prefix match on city/country/nickname for strings >= 3 chars
        if q.count >= 3 {
            if let prefixMatch = ordered.first(where: {
                $0.city.lowercased().hasPrefix(q) ||
                $0.country.lowercased().hasPrefix(q) ||
                ($0.nickname?.lowercased().hasPrefix(q) ?? false) ||
                $0.aliases.contains(where: { $0.hasPrefix(q) })
            }) {
                return prefixMatch
            }
        }

        // 4. Fallback to system IANA timezone identifiers (e.g., "America/Bogota" or "bogota")
        if let exactIANA = TimeZone.knownTimeZoneIdentifiers.first(where: { $0.lowercased() == q }) {
            return makeFallbackCity(identifier: exactIANA)
        }
        if q.count >= 4 {
            let underscored = q.replacingOccurrences(of: " ", with: "_")
            if let cityIANA = TimeZone.knownTimeZoneIdentifiers.first(where: {
                let tail = $0.split(separator: "/").last?.lowercased() ?? ""
                return tail == underscored || tail.hasPrefix(underscored)
            }) {
                return makeFallbackCity(identifier: cityIANA)
            }
        }

        return nil
    }

    public static func search(_ query: String) -> [CityZone] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty {
            return all
        }
        var matches = all.filter { $0.searchBlob.contains(q) }

        // Sort exact / prefix hits higher
        matches.sort { a, b in
            let aScore = matchScore(a, query: q)
            let bScore = matchScore(b, query: q)
            if aScore != bScore { return aScore > bScore }
            return a.city < b.city
        }

        // Also include IANA fallback cities if few curated matches
        if matches.count < 8 && q.count >= 3 {
            let existingIds = Set(matches.map(\.identifier))
            let underscored = q.replacingOccurrences(of: " ", with: "_")
            let extras = TimeZone.knownTimeZoneIdentifiers
                .filter { !existingIds.contains($0) && $0.lowercased().contains(underscored) }
                .prefix(8)
                .map { makeFallbackCity(identifier: $0) }
            matches.append(contentsOf: extras)
        }

        return matches
    }

    private static func matchScore(_ city: CityZone, query: String) -> Int {
        if city.city.lowercased() == query || city.aliases.contains(query) { return 100 }
        if city.country.lowercased() == query { return 90 }
        if city.city.lowercased().hasPrefix(query) { return 70 }
        if city.country.lowercased().hasPrefix(query) { return 60 }
        if city.aliases.contains(where: { $0.hasPrefix(query) }) { return 50 }
        return 10
    }

    public static func makeFallbackCity(identifier: String) -> CityZone {
        let parts = identifier.split(separator: "/")
        let city = (parts.last.map(String.init) ?? identifier).replacingOccurrences(of: "_", with: " ")
        let region = parts.count > 1 ? String(parts.first!).replacingOccurrences(of: "_", with: " ") : "World"
        return CityZone(identifier: identifier, city: city, country: region, flag: "🌍")
    }
}
