import Foundation

public struct DSTNotice: Sendable, Hashable {
    /// The seasonal code the user typed, e.g. "NZST" or "PST".
    public let typedAbbreviation: String
    /// The actual active abbreviation on that date, e.g. "NZDT" or "PDT".
    public let activeAbbreviation: String
    /// Friendly one-line explanation for someone who doesn't track DST.
    public let message: String
    /// Alternative date if interpreted literally as the fixed offset instead of local wall time.
    public let literalDate: Date
    public let literalEndDate: Date?
    public let literalOffsetLabel: String
}

public struct ParsedTimeQuery: Sendable, Hashable {
    public let rawQuery: String
    public let sourceCity: CityZone
    public let targetCity: CityZone
    public let startDate: Date
    public let endDate: Date?
    /// True if user typed a bare zone like "nz" or "london" without a specific time.
    public let isZoneOnlyLookup: Bool
    /// True if user typed an ambiguous 1–12 hour without am/pm (e.g. "3 nz").
    public let isAmbiguousMeridiem: Bool
    /// Populated when the user wrote e.g. "3pm nzst" during NZDT — we auto-adjust to real NZ local time!
    public let dstNotice: DSTNotice?

    public func flippingMeridiem() -> ParsedTimeQuery {
        let cal = TimeFormatterHelper.calendar(in: sourceCity.timeZone)
        let hour = cal.component(.hour, from: startDate)
        let deltaHours = hour < 12 ? 12 : -12
        let newStart = startDate.addingTimeInterval(Double(deltaHours) * 3600)
        let newEnd = endDate?.addingTimeInterval(Double(deltaHours) * 3600)
        let newNotice = dstNotice.map { notice in
            DSTNotice(
                typedAbbreviation: notice.typedAbbreviation,
                activeAbbreviation: notice.activeAbbreviation,
                message: notice.message,
                literalDate: notice.literalDate.addingTimeInterval(Double(deltaHours) * 3600),
                literalEndDate: notice.literalEndDate?.addingTimeInterval(Double(deltaHours) * 3600),
                literalOffsetLabel: notice.literalOffsetLabel
            )
        }
        return ParsedTimeQuery(
            rawQuery: rawQuery,
            sourceCity: sourceCity,
            targetCity: targetCity,
            startDate: newStart,
            endDate: newEnd,
            isZoneOnlyLookup: isZoneOnlyLookup,
            isAmbiguousMeridiem: isAmbiguousMeridiem,
            dstNotice: newNotice
        )
    }
}

public enum TimeParser {
    private struct TimeOfDay {
        let hour: Int
        let minute: Int
        let isAmbiguousMeridiem: Bool
    }

    private struct TimeRangeResult {
        let start: TimeOfDay
        let end: TimeOfDay?
        let remainingText: String
    }

    private enum DateModifier {
        case today
        case dayOffset(Int)
        case weekday(Int, nextWeek: Bool) // 1 = Sun ... 7 = Sat
        case monthDay(month: Int, day: Int, year: Int?)
    }

    private struct ZoneResolution {
        let city: CityZone
        let seasonalAbbrev: SeasonalAbbreviationInfo?
    }

    public static func parse(
        _ rawInput: String,
        referenceDate: Date = Date(),
        localTimeZone: TimeZone = .current,
        pinnedCities: [CityZone] = []
    ) -> ParsedTimeQuery? {
        let trimmed = rawInput.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let localCity = resolveLocalCity(localTimeZone: localTimeZone, pinnedCities: pinnedCities)

        // 1. Check relative offsets first: "in 2 hours", "in 30 mins", "+3h", "-1.5h"
        if let relative = parseRelativeOffset(trimmed, referenceDate: referenceDate, localCity: localCity) {
            return relative
        }

        // Normalize punctuation while keeping colons, hyphens, arrows, slashes, pluses
        var working = trimmed
            .replacingOccurrences(of: "→", with: " -> ")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: ",", with: " ")
            .replacingOccurrences(of: "?", with: " ")
            .replacingOccurrences(of: "(", with: " ")
            .replacingOccurrences(of: ")", with: " ")

        // 2. Extract date modifier (tomorrow, thu, dec 15, 2026-12-15, etc.)
        let (dateMod, afterDate) = extractDateModifier(from: working)
        working = afterDate

        // 3. Extract time or time range (3pm, 10:30am, 14:00, 2-3pm, 2pm to 3:30pm, noon, midnight, now)
        let timeResult = extractTimeOrRange(from: working)
        let afterTime = timeResult?.remainingText ?? working

        // 4. Parse zone(s) from the remaining text (supports "nz", "to nz", "nz to sf", "sf in london", "utc+13")
        let (sourceRes, targetRes) = extractZones(
            from: afterTime,
            localCity: localCity,
            pinnedCities: pinnedCities
        )

        // If no time AND no zone -> not parseable
        if timeResult == nil && sourceRes == nil && targetRes == nil && dateMod == nil {
            return nil
        }

        // Zone-only lookup (e.g. user typed "nz", "london", "alex", "utc+5:30")
        if timeResult == nil && dateMod == nil {
            guard let zone = sourceRes ?? targetRes else { return nil }
            let target = targetRes != nil && sourceRes != nil ? targetRes!.city : localCity
            return ParsedTimeQuery(
                rawQuery: rawInput,
                sourceCity: zone.city,
                targetCity: target,
                startDate: referenceDate,
                endDate: nil,
                isZoneOnlyLookup: true,
                isAmbiguousMeridiem: false,
                dstNotice: nil
            )
        }

        // Determine source and target cities
        let effectiveSource: ZoneResolution
        let effectiveTarget: CityZone

        if let src = sourceRes, let tgt = targetRes {
            effectiveSource = src
            effectiveTarget = tgt.city
        } else if let src = sourceRes {
            effectiveSource = src
            effectiveTarget = localCity
        } else if let tgt = targetRes {
            // e.g. "3pm to nz" -> from local to nz
            effectiveSource = ZoneResolution(city: localCity, seasonalAbbrev: nil)
            effectiveTarget = tgt.city
        } else {
            // Time only (e.g. "3pm" or "tomorrow 10am") -> local time!
            effectiveSource = ZoneResolution(city: localCity, seasonalAbbrev: nil)
            effectiveTarget = localCity
        }

        let sourceTZ = effectiveSource.city.timeZone
        let baseDay = resolveBaseDate(
            modifier: dateMod,
            referenceDate: referenceDate,
            in: sourceTZ
        )

        let chosenTime: TimeOfDay
        if let tr = timeResult {
            chosenTime = tr.start
        } else {
            // Date modifier only (e.g. "tomorrow nz") -> keep current hour:min in source zone
            let cal = TimeFormatterHelper.calendar(in: sourceTZ)
            chosenTime = TimeOfDay(
                hour: cal.component(.hour, from: referenceDate),
                minute: cal.component(.minute, from: referenceDate),
                isAmbiguousMeridiem: false
            )
        }

        guard let startDate = buildDate(
            day: baseDay,
            hour: chosenTime.hour,
            minute: chosenTime.minute,
            in: sourceTZ
        ) else {
            return nil
        }

        var endDate: Date?
        if let endTod = timeResult?.end {
            if var computedEnd = buildDate(day: baseDay, hour: endTod.hour, minute: endTod.minute, in: sourceTZ) {
                if computedEnd <= startDate {
                    computedEnd = computedEnd.addingTimeInterval(12 * 3600)
                    if computedEnd <= startDate {
                        computedEnd = computedEnd.addingTimeInterval(12 * 3600)
                    }
                }
                endDate = computedEnd
            }
        }

        // Check for seasonal DST mismatch (e.g. user typed "3pm nzst" in December when Auckland is on NZDT)
        let dstNotice = buildDSTNotice(
            seasonal: effectiveSource.seasonalAbbrev,
            sourceTZ: sourceTZ,
            baseDay: baseDay,
            startTod: chosenTime,
            endTod: timeResult?.end,
            resolvedStart: startDate,
            referenceDate: referenceDate
        )

        return ParsedTimeQuery(
            rawQuery: rawInput,
            sourceCity: effectiveSource.city,
            targetCity: effectiveTarget,
            startDate: startDate,
            endDate: endDate,
            isZoneOnlyLookup: false,
            isAmbiguousMeridiem: chosenTime.isAmbiguousMeridiem,
            dstNotice: dstNotice
        )
    }

    // MARK: - Relative Offsets ("in 3 hours", "in 45m", "+2h")

    private static func parseRelativeOffset(
        _ text: String,
        referenceDate: Date,
        localCity: CityZone
    ) -> ParsedTimeQuery? {
        let lower = text.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        if lower == "now" {
            return ParsedTimeQuery(
                rawQuery: text,
                sourceCity: localCity,
                targetCity: localCity,
                startDate: referenceDate,
                endDate: nil,
                isZoneOnlyLookup: false,
                isAmbiguousMeridiem: false,
                dstNotice: nil
            )
        }

        let pattern = #"^(?:in\s+)?([+-]?\d+(?:\.\d+)?)\s*(h|hr|hrs|hour|hours|m|min|mins|minute|minutes)$"#
        guard
            let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
            let match = regex.firstMatch(in: lower, range: NSRange(lower.startIndex..., in: lower)),
            let numRange = Range(match.range(at: 1), in: lower),
            let unitRange = Range(match.range(at: 2), in: lower),
            let value = Double(lower[numRange])
        else {
            return nil
        }

        // Require either "in " prefix or explicit +/- sign so "3h" alone doesn't hijack weird inputs,
        // actually "in 2h", "+2h", "-30m", "2 hours" are all unambiguous if the whole query matches!
        let unit = String(lower[unitRange])
        let seconds = unit.hasPrefix("h") ? value * 3600 : value * 60
        return ParsedTimeQuery(
            rawQuery: text,
            sourceCity: localCity,
            targetCity: localCity,
            startDate: referenceDate.addingTimeInterval(seconds),
            endDate: nil,
            isZoneOnlyLookup: false,
            isAmbiguousMeridiem: false,
            dstNotice: nil
        )
    }

    // MARK: - Date Modifier Extraction

    private static func extractDateModifier(from input: String) -> (DateModifier?, String) {
        var text = input

        // 1. ISO date: YYYY-MM-DD
        if let match = firstMatch(pattern: #"\b(20\d{2})-(\d{1,2})-(\d{1,2})\b"#, in: text),
           let y = Int(match.groups[1]), let m = Int(match.groups[2]), let d = Int(match.groups[3]),
           (1...12).contains(m), (1...31).contains(d) {
            text = removing(match.fullRange, from: text)
            return (.monthDay(month: m, day: d, year: y), text)
        }

        // 2. Named month + day: "dec 15", "december 15th", "15 dec", "15th december"
        let months: [String: Int] = [
            "jan": 1, "january": 1, "feb": 2, "february": 2, "mar": 3, "march": 3,
            "apr": 4, "april": 4, "may": 5, "jun": 6, "june": 6,
            "jul": 7, "july": 7, "aug": 8, "august": 8, "sep": 9, "sept": 9, "september": 9,
            "oct": 10, "october": 10, "nov": 11, "november": 11, "dec": 12, "december": 12
        ]
        let monthKeys = months.keys.sorted { $0.count > $1.count }.joined(separator: "|")

        if let match = firstMatch(pattern: #"\b("# + monthKeys + #")\s+(\d{1,2})(?:st|nd|rd|th)?\b"#, in: text),
           let m = months[match.groups[1].lowercased()],
           let d = Int(match.groups[2]), (1...31).contains(d) {
            text = removing(match.fullRange, from: text)
            return (.monthDay(month: m, day: d, year: nil), text)
        }

        if let match = firstMatch(pattern: #"\b(\d{1,2})(?:st|nd|rd|th)?\s+("# + monthKeys + #")\b"#, in: text),
           let d = Int(match.groups[1]), (1...31).contains(d),
           let m = months[match.groups[2].lowercased()] {
            text = removing(match.fullRange, from: text)
            return (.monthDay(month: m, day: d, year: nil), text)
        }

        // 3. Relative day keywords: tomorrow, yesterday, today
        if let match = firstMatch(pattern: #"\b(tomorrow|tmrw|tmr|tom)\b"#, in: text) {
            text = removing(match.fullRange, from: text)
            return (.dayOffset(1), text)
        }
        if let match = firstMatch(pattern: #"\b(yesterday|yest)\b"#, in: text) {
            text = removing(match.fullRange, from: text)
            return (.dayOffset(-1), text)
        }
        if let match = firstMatch(pattern: #"\b(today|tod)\b"#, in: text) {
            text = removing(match.fullRange, from: text)
            return (.today, text)
        }

        // 4. Weekday: "(next)? mon/tue/wed/thu/fri/sat/sun"
        let weekdays: [String: Int] = [
            "sun": 1, "sunday": 1,
            "mon": 2, "monday": 2,
            "tue": 3, "tues": 3, "tuesday": 3,
            "wed": 4, "weds": 4, "wednesday": 4,
            "thu": 5, "thur": 5, "thurs": 5, "thursday": 5,
            "fri": 6, "friday": 6,
            "sat": 7, "saturday": 7
        ]
        let wdKeys = weekdays.keys.sorted { $0.count > $1.count }.joined(separator: "|")
        if let match = firstMatch(pattern: #"\b(?:(next)\s+)?("# + wdKeys + #")\b"#, in: text),
           let wd = weekdays[match.groups[2].lowercased()] {
            let isNext = !match.groups[1].isEmpty
            text = removing(match.fullRange, from: text)
            return (.weekday(wd, nextWeek: isNext), text)
        }

        return (nil, text)
    }

    // MARK: - Time & Time Range Extraction

    private static func extractTimeOrRange(from input: String) -> TimeRangeResult? {
        // 1. Named times: noon / midnight / now
        if let match = firstMatch(pattern: #"\b(?:12\s+)?(noon|midday)\b"#, in: input) {
            return TimeRangeResult(
                start: TimeOfDay(hour: 12, minute: 0, isAmbiguousMeridiem: false),
                end: nil,
                remainingText: removing(match.fullRange, from: input)
            )
        }
        if let match = firstMatch(pattern: #"\b(?:12\s+)?midnight\b"#, in: input) {
            return TimeRangeResult(
                start: TimeOfDay(hour: 0, minute: 0, isAmbiguousMeridiem: false),
                end: nil,
                remainingText: removing(match.fullRange, from: input)
            )
        }

        // 2. Time range with am/pm or 24h:
        // e.g. "2-3pm", "2:30 - 3:30pm", "11am-1pm", "2pm to 4pm", "14:00-15:30", "14:00 to 15:00"
        let rangePattern = #"(?<![+\-\w])(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm)?\s*(?:-|to)\s*(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm)?(?![\w])"#
        if let match = firstMatch(pattern: rangePattern, in: input) {
            let h1Raw = Int(match.groups[1]) ?? -1
            let m1 = Int(match.groups[2]) ?? 0
            let ap1 = match.groups[3].lowercased()
            let h2Raw = Int(match.groups[4]) ?? -1
            let m2 = Int(match.groups[5]) ?? 0
            let ap2 = match.groups[6].lowercased()

            let hasAnyMeridiem = !ap1.isEmpty || !ap2.isEmpty
            let hasAnyMinutes = !match.groups[2].isEmpty || !match.groups[5].isEmpty

            // Ensure it looks like a real time range (not e.g. random numbers)
            if (hasAnyMeridiem || hasAnyMinutes),
               (0...23).contains(h1Raw), (0...23).contains(h2Raw),
               (0...59).contains(m1), (0...59).contains(m2) {

                let resolvedEnd = resolveTimeOfDay(hour: h2Raw, minute: m2, meridiem: ap2.isEmpty ? nil : ap2)
                let inferredStartMeridiem: String?
                if !ap1.isEmpty {
                    inferredStartMeridiem = ap1
                } else if !ap2.isEmpty {
                    // Smart inference: "2-3pm" -> 2pm-3pm; "11-1pm" -> 11am-1pm; "10-12pm" -> 10am-12pm
                    if ap2 == "pm" {
                        if h2Raw == 12 || (h1Raw > h2Raw && h1Raw <= 11) {
                            inferredStartMeridiem = "am"
                        } else {
                            inferredStartMeridiem = "pm"
                        }
                    } else {
                        inferredStartMeridiem = ap2
                    }
                } else {
                    inferredStartMeridiem = nil
                }

                if let startTod = resolveTimeOfDay(hour: h1Raw, minute: m1, meridiem: inferredStartMeridiem),
                   let endTod = resolvedEnd {
                    return TimeRangeResult(
                        start: startTod,
                        end: endTod,
                        remainingText: removing(match.fullRange, from: input)
                    )
                }
            }
        }

        // 3. Explicit AM/PM single time: "3pm", "3:30 pm", "3.30pm", "10 am"
        let ampmPattern = #"(?<![+\-\w])(\d{1,2})(?:[:.](\d{2}))?\s*(am|pm)\b"#
        if let match = firstMatch(pattern: ampmPattern, in: input),
           let h = Int(match.groups[1]), (1...12).contains(h) {
            let m = Int(match.groups[2]) ?? 0
            if (0...59).contains(m),
               let tod = resolveTimeOfDay(hour: h, minute: m, meridiem: match.groups[3].lowercased()) {
                return TimeRangeResult(
                    start: tod,
                    end: nil,
                    remainingText: removing(match.fullRange, from: input)
                )
            }
        }

        // 4. 24-hour or colon time without AM/PM: "14:30", "09:00", "9:30"
        // Exclude UTC offset patterns like "+5:30" or "utc+5:30" via negative lookbehind
        let colonPattern = #"(?<![+\-:\w])(\d{1,2}):(\d{2})(?![\w])"#
        if let match = firstMatch(pattern: colonPattern, in: input),
           let h = Int(match.groups[1]), let m = Int(match.groups[2]),
           (0...23).contains(h), (0...59).contains(m) {
            let isLeadingZero = match.groups[1].hasPrefix("0") && match.groups[1].count == 2
            let is24 = h == 0 || h >= 13 || isLeadingZero
            let tod: TimeOfDay
            if is24 {
                tod = TimeOfDay(hour: h, minute: m, isAmbiguousMeridiem: false)
            } else {
                // e.g. "9:30 nz" -> smart guess daytime (8-11 AM, 1-7 PM, 12 PM) + flag ambiguous so user can 1-click flip
                let guessedHour = (h >= 1 && h <= 7) ? h + 12 : h
                tod = TimeOfDay(hour: guessedHour, minute: m, isAmbiguousMeridiem: true)
            }
            return TimeRangeResult(
                start: tod,
                end: nil,
                remainingText: removing(match.fullRange, from: input)
            )
        }

        // 5. Bare 4-digit military time: "1500 nz", "0930 uk"
        let milPattern = #"(?<![+\-\w])([01]\d|2[0-3])([0-5]\d)(?:\s*(?:hrs?|h))?\b"#
        if let match = firstMatch(pattern: milPattern, in: input),
           let h = Int(match.groups[1]), let m = Int(match.groups[2]) {
            return TimeRangeResult(
                start: TimeOfDay(hour: h, minute: m, isAmbiguousMeridiem: false),
                end: nil,
                remainingText: removing(match.fullRange, from: input)
            )
        }

        // 6. Bare hour next to a zone: "3 nz", "15 nz", "9 sf"
        // Exclude numbers preceded by + or - (so "utc+8" or "gmt-5" is NOT treated as an hour!)
        let bareHourPattern = #"(?<![+\-\w])(\d{1,2})\b"#
        if let match = firstMatch(pattern: bareHourPattern, in: input),
           let h = Int(match.groups[1]), (0...23).contains(h) {
            let remaining = removing(match.fullRange, from: input).trimmingCharacters(in: .whitespacesAndNewlines)
            // Only accept bare hour if there is also something else (like a zone)
            if !remaining.isEmpty {
                let tod: TimeOfDay
                if h == 0 || h >= 13 {
                    tod = TimeOfDay(hour: h, minute: 0, isAmbiguousMeridiem: false)
                } else {
                    let guessedHour = (h >= 1 && h <= 7) ? h + 12 : h
                    tod = TimeOfDay(hour: guessedHour, minute: 0, isAmbiguousMeridiem: true)
                }
                return TimeRangeResult(start: tod, end: nil, remainingText: remaining)
            }
        }

        return nil
    }

    private static func resolveTimeOfDay(hour: Int, minute: Int, meridiem: String?) -> TimeOfDay? {
        guard (0...59).contains(minute) else { return nil }
        if let ap = meridiem {
            guard (1...12).contains(hour) else { return nil }
            let h24: Int
            if ap == "am" {
                h24 = hour == 12 ? 0 : hour
            } else {
                h24 = hour == 12 ? 12 : hour + 12
            }
            return TimeOfDay(hour: h24, minute: minute, isAmbiguousMeridiem: false)
        } else {
            guard (0...23).contains(hour) else { return nil }
            return TimeOfDay(hour: hour, minute: minute, isAmbiguousMeridiem: false)
        }
    }

    // MARK: - Zone Extraction

    private static func extractZones(
        from raw: String,
        localCity: CityZone,
        pinnedCities: [CityZone]
    ) -> (source: ZoneResolution?, target: ZoneResolution?) {
        let cleaned = stripNoiseWords(raw)
        guard !cleaned.isEmpty else { return (nil, nil) }

        // Check for directional conversion separators: "nz to sf", "to nz", "sf in london", "nyc -> tokyo"
        let separators = [" -> ", " to ", " in ", " into ", " for "]
        let padded = " \(cleaned) "
        for sep in separators {
            if let range = padded.range(of: sep, options: .caseInsensitive) {
                let left = String(padded[..<range.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let right = String(padded[range.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)

                let leftZone = resolveZonePhrase(left, localCity: localCity, pinnedCities: pinnedCities)
                let rightZone = resolveZonePhrase(right, localCity: localCity, pinnedCities: pinnedCities)

                if leftZone != nil || rightZone != nil {
                    return (leftZone, rightZone)
                }
            }
        }

        // Single zone phrase
        if let single = resolveZonePhrase(cleaned, localCity: localCity, pinnedCities: pinnedCities) {
            return (single, nil)
        }

        return (nil, nil)
    }

    private static func stripNoiseWords(_ input: String) -> String {
        let noise: Set<String> = [
            "at", "on", "time", "local", "around", "about", "this", "the", "a",
            "does", "work", "works", "what", "is", "that", "how", "would", "be",
            "meeting", "call", "sync", "with", "from", "by", "hrs", "hours"
        ]
        let tokens = input
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
            .filter { token in
                let lower = token.lowercased().trimmingCharacters(in: .punctuationCharacters)
                return !lower.isEmpty && !noise.contains(lower)
            }
        return tokens.joined(separator: " ")
    }

    private static func resolveZonePhrase(
        _ phrase: String,
        localCity: CityZone,
        pinnedCities: [CityZone]
    ) -> ZoneResolution? {
        let trimmed = phrase.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !trimmed.isEmpty else { return nil }

        // "my", "me", "mine", "here", "home", "local" -> user's local timezone
        if ["my", "me", "mine", "here", "home", "local", "my time"].contains(trimmed) {
            return ZoneResolution(city: localCity, seasonalAbbrev: nil)
        }

        // Numeric UTC / GMT offset: "utc+13", "gmt-5", "+5:30", "-08:00", "utc+5.5"
        if let numeric = parseNumericOffset(trimmed) {
            return ZoneResolution(city: numeric, seasonalAbbrev: nil)
        }

        // Seasonal abbreviation exact match (e.g. "nzst", "pst", "est", "bst", "cet", "aest")
        if let seasonal = WorldDirectory.seasonalAbbreviations[trimmed] {
            let city = WorldDirectory.all.first(where: { $0.identifier == seasonal.zoneIdentifier })
                ?? WorldDirectory.makeFallbackCity(identifier: seasonal.zoneIdentifier)
            return ZoneResolution(city: city, seasonalAbbrev: seasonal)
        }

        // Full phrase lookup in directory / pinned nicknames
        if let city = WorldDirectory.find(token: trimmed, pinnedCities: pinnedCities) {
            return ZoneResolution(city: city, seasonalAbbrev: nil)
        }

        // Try sub-phrases (for messy email pastes with extra words like "alex nz" or "call london office")
        let words = trimmed.split(separator: " ").map(String.init)
        if words.count > 1 {
            // Try 2-word combinations first (e.g. "new zealand", "san francisco", "hong kong")
            for i in 0..<(words.count - 1) {
                let pair = "\(words[i]) \(words[i + 1])"
                if let city = WorldDirectory.find(token: pair, pinnedCities: pinnedCities) {
                    return ZoneResolution(city: city, seasonalAbbrev: nil)
                }
            }
            // Then single words (preferring seasonal abbrev or pinned nickname or curated city)
            for word in words {
                if let seasonal = WorldDirectory.seasonalAbbreviations[word] {
                    let city = WorldDirectory.all.first(where: { $0.identifier == seasonal.zoneIdentifier })
                        ?? WorldDirectory.makeFallbackCity(identifier: seasonal.zoneIdentifier)
                    return ZoneResolution(city: city, seasonalAbbrev: seasonal)
                }
                if let city = WorldDirectory.find(token: word, pinnedCities: pinnedCities) {
                    return ZoneResolution(city: city, seasonalAbbrev: nil)
                }
            }
        }

        return nil
    }

    private static func parseNumericOffset(_ text: String) -> CityZone? {
        let pattern = #"^(?:(?:utc|gmt)\s*)?([+-])\s*(\d{1,2})(?::(\d{2})|\.5)?$"#
        guard
            let match = firstMatch(pattern: pattern, in: text),
            let hours = Int(match.groups[2]), hours <= 14
        else {
            return nil
        }
        let sign = match.groups[1] == "-" ? -1 : 1
        let mins: Int
        if text.hasSuffix(".5") {
            mins = 30
        } else if !match.groups[3].isEmpty, let m = Int(match.groups[3]), m < 60 {
            mins = m
        } else {
            mins = 0
        }
        let totalSecs = sign * (hours * 3600 + mins * 60)
        guard let tz = TimeZone(secondsFromGMT: totalSecs) else { return nil }
        let label = TimeFormatterHelper.formatUTCOffset(seconds: totalSecs)
        return CityZone(
            id: "fixed_\(totalSecs)",
            identifier: tz.identifier,
            city: label,
            country: "Fixed Offset",
            flag: "🌐"
        )
    }

    // MARK: - Date Construction & DST Awareness

    private static func resolveBaseDate(
        modifier: DateModifier?,
        referenceDate: Date,
        in timeZone: TimeZone
    ) -> Date {
        let cal = TimeFormatterHelper.calendar(in: timeZone)
        let todayStart = cal.startOfDay(for: referenceDate)

        guard let modifier else { return todayStart }

        switch modifier {
        case .today:
            return todayStart
        case .dayOffset(let days):
            return cal.date(byAdding: .day, value: days, to: todayStart) ?? todayStart
        case .weekday(let targetWeekday, let nextWeek):
            let currentWeekday = cal.component(.weekday, from: todayStart)
            var delta = targetWeekday - currentWeekday
            if delta < 0 || (delta == 0 && nextWeek) {
                delta += 7
            }
            if nextWeek && delta < 7 && targetWeekday > currentWeekday {
                // e.g. on Monday, "next Friday" -> upcoming Friday or Friday next week; keep +7 when user says "next"
                delta += 7
            }
            return cal.date(byAdding: .day, value: delta, to: todayStart) ?? todayStart
        case .monthDay(let month, let day, let explicitYear):
            let currentYear = cal.component(.year, from: todayStart)
            let year = explicitYear ?? currentYear
            var comps = DateComponents(year: year, month: month, day: day)
            if var candidate = cal.date(from: comps) {
                // If user typed "jan 5" in December without a year, roll forward to next year
                if explicitYear == nil && candidate < todayStart.addingTimeInterval(-30 * 86400) {
                    comps.year = currentYear + 1
                    candidate = cal.date(from: comps) ?? candidate
                }
                return candidate
            }
            return todayStart
        }
    }

    private static func buildDate(day: Date, hour: Int, minute: Int, in timeZone: TimeZone) -> Date? {
        let cal = TimeFormatterHelper.calendar(in: timeZone)
        var comps = cal.dateComponents([.year, .month, .day], from: day)
        comps.hour = hour
        comps.minute = minute
        comps.second = 0
        return cal.date(from: comps)
    }

    private static func buildDSTNotice(
        seasonal: SeasonalAbbreviationInfo?,
        sourceTZ: TimeZone,
        baseDay: Date,
        startTod: TimeOfDay,
        endTod: TimeOfDay?,
        resolvedStart: Date,
        referenceDate: Date
    ) -> DSTNotice? {
        guard let seasonal else { return nil }
        let isActuallyDST = sourceTZ.isDaylightSavingTime(for: resolvedStart)
        guard isActuallyDST != seasonal.expectsDST else { return nil }

        let activeAbbr = TimeFormatterHelper.abbreviation(for: sourceTZ, at: resolvedStart)
        let activeOffset = TimeFormatterHelper.utcOffsetString(for: sourceTZ, at: resolvedStart)
        let literalTZ = TimeZone(secondsFromGMT: seasonal.literalOffsetSeconds) ?? sourceTZ

        // Build literal date using the same calendar wall date/time in the fixed offset
        let sourceCal = TimeFormatterHelper.calendar(in: sourceTZ)
        var literalComps = sourceCal.dateComponents([.year, .month, .day], from: baseDay)
        literalComps.hour = startTod.hour
        literalComps.minute = startTod.minute
        literalComps.second = 0
        var literalCal = Calendar(identifier: .gregorian)
        literalCal.timeZone = literalTZ
        guard let literalDate = literalCal.date(from: literalComps) else { return nil }

        var literalEnd: Date?
        if let endTod {
            literalComps.hour = endTod.hour
            literalComps.minute = endTod.minute
            if var endCandidate = literalCal.date(from: literalComps) {
                if endCandidate <= literalDate {
                    endCandidate = endCandidate.addingTimeInterval(12 * 3600)
                }
                literalEnd = endCandidate
            }
        }

        let phaseName = isActuallyDST ? "Daylight Time" : "Standard Time"
        let sameDayAsNow = TimeFormatterHelper.relativeDayLabel(for: resolvedStart, comparedTo: referenceDate, in: sourceTZ) == "Today"
        let whenPhrase = sameDayAsNow ? "right now" : "on \(TimeFormatterHelper.formatShortDate(resolvedStart, in: sourceTZ))"

        let message = "\(seasonal.regionLabel) is on \(phaseName) (\(activeAbbr), \(activeOffset)) \(whenPhrase) — adjusted automatically."

        return DSTNotice(
            typedAbbreviation: seasonal.code,
            activeAbbreviation: activeAbbr,
            message: message,
            literalDate: literalDate,
            literalEndDate: literalEnd,
            literalOffsetLabel: TimeFormatterHelper.formatUTCOffset(seconds: seasonal.literalOffsetSeconds)
        )
    }

    private static func resolveLocalCity(localTimeZone: TimeZone, pinnedCities: [CityZone]) -> CityZone {
        if let pinned = pinnedCities.first(where: { $0.identifier == localTimeZone.identifier }) {
            return pinned
        }
        if let curated = WorldDirectory.all.first(where: { $0.identifier == localTimeZone.identifier }) {
            return curated
        }
        return WorldDirectory.makeFallbackCity(identifier: localTimeZone.identifier)
    }

    // MARK: - Regex Utilities

    private struct RegexHit {
        let fullRange: Range<String.Index>
        let groups: [String]
    }

    private static func firstMatch(pattern: String, in text: String) -> RegexHit? {
        guard
            let regex = try? NSRegularExpression(pattern: pattern, options: .caseInsensitive),
            let match = regex.firstMatch(in: text, range: NSRange(text.startIndex..., in: text)),
            let fullRange = Range(match.range, in: text)
        else {
            return nil
        }
        var groups: [String] = []
        for idx in 0..<match.numberOfRanges {
            if let r = Range(match.range(at: idx), in: text) {
                groups.append(String(text[r]))
            } else {
                groups.append("")
            }
        }
        return RegexHit(fullRange: fullRange, groups: groups)
    }

    private static func removing(_ range: Range<String.Index>, from text: String) -> String {
        var copy = text
        copy.replaceSubrange(range, with: " ")
        return copy
    }
}
