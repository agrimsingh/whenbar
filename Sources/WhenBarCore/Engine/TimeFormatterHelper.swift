import Foundation

public enum HourComfort: String, Sendable {
    case working   // 09:00 - 17:59
    case shoulder  // 07:00 - 08:59 or 18:00 - 20:59
    case sleeping  // 21:00 - 06:59

    public var label: String {
        switch self {
        case .working: return "Work hours"
        case .shoulder: return "Early / Evening"
        case .sleeping: return "Late / Asleep"
        }
    }
}

public struct UpcomingDSTTransition: Sendable, Hashable {
    public let date: Date
    public let daysAway: Int
    public let shiftMinutes: Int // +60 (spring forward) or -60 (fall back)
    public let summary: String
}

public enum TimeFormatterHelper {
    /// Friendly timezone abbreviations so macOS doesn't fall back to ugly "GMT+13" or "GMT+8".
    private static let friendlyAbbreviations: [String: (standard: String, daylight: String)] = [
        "Asia/Singapore": ("SGT", "SGT"),
        "Pacific/Auckland": ("NZST", "NZDT"),
        "Australia/Sydney": ("AEST", "AEDT"),
        "Australia/Melbourne": ("AEST", "AEDT"),
        "Australia/Brisbane": ("AEST", "AEST"),
        "Australia/Adelaide": ("ACST", "ACDT"),
        "Australia/Perth": ("AWST", "AWST"),
        "Asia/Tokyo": ("JST", "JST"),
        "Asia/Seoul": ("KST", "KST"),
        "Asia/Hong_Kong": ("HKT", "HKT"),
        "Asia/Taipei": ("CST", "CST"),
        "Asia/Shanghai": ("CST", "CST"),
        "Asia/Manila": ("PHT", "PHT"),
        "Asia/Kuala_Lumpur": ("MYT", "MYT"),
        "Asia/Bangkok": ("ICT", "ICT"),
        "Asia/Ho_Chi_Minh": ("ICT", "ICT"),
        "Asia/Jakarta": ("WIB", "WIB"),
        "Asia/Makassar": ("WITA", "WITA"),
        "Asia/Kolkata": ("IST", "IST"),
        "Asia/Kathmandu": ("NPT", "NPT"),
        "Asia/Dubai": ("GST", "GST"),
        "Asia/Jerusalem": ("IST", "IDT"),
        "Europe/London": ("GMT", "BST"),
        "Europe/Dublin": ("GMT", "IST"),
        "Europe/Lisbon": ("WET", "WEST"),
        "Europe/Paris": ("CET", "CEST"),
        "Europe/Berlin": ("CET", "CEST"),
        "Europe/Amsterdam": ("CET", "CEST"),
        "Europe/Zurich": ("CET", "CEST"),
        "Europe/Madrid": ("CET", "CEST"),
        "Europe/Rome": ("CET", "CEST"),
        "Europe/Stockholm": ("CET", "CEST"),
        "Europe/Warsaw": ("CET", "CEST"),
        "Europe/Helsinki": ("EET", "EEST"),
        "Europe/Athens": ("EET", "EEST"),
        "Europe/Istanbul": ("TRT", "TRT"),
        "America/Los_Angeles": ("PST", "PDT"),
        "America/Vancouver": ("PST", "PDT"),
        "America/Phoenix": ("MST", "MST"),
        "America/Denver": ("MST", "MDT"),
        "America/Chicago": ("CST", "CDT"),
        "America/New_York": ("EST", "EDT"),
        "America/Toronto": ("EST", "EDT"),
        "Pacific/Honolulu": ("HST", "HST"),
        "America/Sao_Paulo": ("BRT", "BRT"),
        "Africa/Johannesburg": ("SAST", "SAST"),
        "UTC": ("UTC", "UTC"),
        "GMT": ("UTC", "UTC"),
    ]

    public static func abbreviation(for timeZone: TimeZone, at date: Date) -> String {
        if let pair = friendlyAbbreviations[timeZone.identifier] {
            return timeZone.isDaylightSavingTime(for: date) ? pair.daylight : pair.standard
        }
        if let abbr = timeZone.abbreviation(for: date), !abbr.isEmpty {
            return abbr
        }
        return utcOffsetString(for: timeZone, at: date)
    }

    public static func utcOffsetString(for timeZone: TimeZone, at date: Date) -> String {
        let secs = timeZone.secondsFromGMT(for: date)
        return formatUTCOffset(seconds: secs)
    }

    public static func formatUTCOffset(seconds: Int) -> String {
        if seconds == 0 { return "UTC" }
        let sign = seconds >= 0 ? "+" : "−"
        let absSecs = abs(seconds)
        let hours = absSecs / 3600
        let mins = (absSecs % 3600) / 60
        if mins == 0 {
            return "UTC\(sign)\(hours)"
        }
        return String(format: "UTC%@%d:%02d", sign, hours, mins)
    }

    public static func formatTime(_ date: Date, in timeZone: TimeZone, use24Hour: Bool = false) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = use24Hour ? "HH:mm" : "h:mm a"
        return formatter.string(from: date)
    }

    public static func formatCompactTime(_ date: Date, in timeZone: TimeZone, use24Hour: Bool = false) -> String {
        let cal = calendar(in: timeZone)
        let mins = cal.component(.minute, from: date)
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        if use24Hour {
            formatter.dateFormat = "HH:mm"
        } else {
            formatter.dateFormat = mins == 0 ? "ha" : "h:mma"
        }
        return formatter.string(from: date).lowercased()
    }

    public static func formatShortDate(_ date: Date, in timeZone: TimeZone) -> String {
        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = timeZone
        formatter.dateFormat = "EEE, MMM d"
        return formatter.string(from: date)
    }

    public static func formatTimeRange(
        start: Date,
        end: Date,
        in timeZone: TimeZone,
        use24Hour: Bool = false
    ) -> String {
        let startStr = formatTime(start, in: timeZone, use24Hour: use24Hour)
        let endStr = formatTime(end, in: timeZone, use24Hour: use24Hour)
        if !use24Hour {
            let startSuffix = startStr.suffix(2)
            let endSuffix = endStr.suffix(2)
            if startSuffix == endSuffix {
                let trimmedStart = startStr.dropLast(3)
                return "\(trimmedStart) – \(endStr)"
            }
        }
        return "\(startStr) – \(endStr)"
    }

    /// Relative offset string from `base` (usually local) to `target`, e.g. "+5h", "−16h", "−2.5h", "Same".
    public static func relativeOffsetLabel(
        from base: TimeZone,
        to target: TimeZone,
        at date: Date
    ) -> String {
        let diffSecs = target.secondsFromGMT(for: date) - base.secondsFromGMT(for: date)
        if diffSecs == 0 { return "Same" }
        let sign = diffSecs > 0 ? "+" : "−"
        let absSecs = abs(diffSecs)
        let hours = absSecs / 3600
        let mins = (absSecs % 3600) / 60
        if mins == 0 {
            return "\(sign)\(hours)h"
        } else if mins == 30 {
            return "\(sign)\(hours).5h"
        } else {
            return "\(sign)\(hours)h\(mins)m"
        }
    }

    /// Plain-English offset description, e.g. "5h ahead of you", "16h behind you", "same time as you".
    public static func plainOffsetDescription(
        from base: TimeZone,
        to target: TimeZone,
        at date: Date
    ) -> String {
        let diffSecs = target.secondsFromGMT(for: date) - base.secondsFromGMT(for: date)
        if diffSecs == 0 { return "same time" }
        let absSecs = abs(diffSecs)
        let hours = absSecs / 3600
        let mins = (absSecs % 3600) / 60
        let magnitude: String
        if mins == 0 {
            magnitude = "\(hours)h"
        } else if mins == 30 {
            magnitude = "\(hours).5h"
        } else {
            magnitude = "\(hours)h \(mins)m"
        }
        return diffSecs > 0 ? "\(magnitude) ahead" : "\(magnitude) behind"
    }

    /// Day difference between `date` viewed in `target` vs `date` viewed in `base`.
    /// Returns +1 if `target` is tomorrow compared to `base`, -1 if yesterday, 0 if same calendar day.
    public static func dayDelta(
        for date: Date,
        in target: TimeZone,
        comparedTo base: TimeZone
    ) -> Int {
        var baseCal = Calendar(identifier: .gregorian)
        baseCal.timeZone = base
        var targetCal = Calendar(identifier: .gregorian)
        targetCal.timeZone = target

        let baseComps = baseCal.dateComponents([.year, .month, .day], from: date)
        let targetComps = targetCal.dateComponents([.year, .month, .day], from: date)

        var utcCal = Calendar(identifier: .gregorian)
        utcCal.timeZone = TimeZone(secondsFromGMT: 0)!
        guard
            let baseMidnight = utcCal.date(from: baseComps),
            let targetMidnight = utcCal.date(from: targetComps)
        else {
            return 0
        }
        return utcCal.dateComponents([.day], from: baseMidnight, to: targetMidnight).day ?? 0
    }

    /// Day difference between two instants viewed in the SAME timezone (e.g. converted instant vs "today" in local).
    public static func relativeDayLabel(
        for date: Date,
        comparedTo now: Date,
        in timeZone: TimeZone
    ) -> String? {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        let startNow = cal.startOfDay(for: now)
        let startDate = cal.startOfDay(for: date)
        let days = cal.dateComponents([.day], from: startNow, to: startDate).day ?? 0
        switch days {
        case 0: return "Today"
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        default: return nil
        }
    }

    public static func dayDeltaBadge(_ delta: Int) -> String? {
        switch delta {
        case 0: return nil
        case 1: return "Tomorrow"
        case -1: return "Yesterday"
        case let d where d > 1: return "+\(d)d"
        default: return "\(delta)d"
        }
    }

    public static func hourComfort(for date: Date, in timeZone: TimeZone) -> HourComfort {
        let hour = calendar(in: timeZone).component(.hour, from: date)
        if hour >= 9 && hour < 18 {
            return .working
        } else if (hour >= 7 && hour < 9) || (hour >= 18 && hour < 21) {
            return .shoulder
        } else {
            return .sleeping
        }
    }

    public static func hourFraction(for date: Date, in timeZone: TimeZone) -> Double {
        let cal = calendar(in: timeZone)
        let h = cal.component(.hour, from: date)
        let m = cal.component(.minute, from: date)
        return Double(h) + Double(m) / 60.0
    }

    /// Detects if a timezone changes clocks for DST within `withinDays` days from `date`.
    public static func upcomingDSTTransition(
        for timeZone: TimeZone,
        after date: Date,
        withinDays: Int = 14
    ) -> UpcomingDSTTransition? {
        guard let next = timeZone.nextDaylightSavingTimeTransition(after: date) else {
            return nil
        }
        let secondsAway = next.timeIntervalSince(date)
        guard secondsAway > 0 && secondsAway <= Double(withinDays) * 86400 else {
            return nil
        }
        let beforeOffset = timeZone.secondsFromGMT(for: next.addingTimeInterval(-60))
        let afterOffset = timeZone.secondsFromGMT(for: next.addingTimeInterval(60))
        let shiftMinutes = (afterOffset - beforeOffset) / 60
        guard shiftMinutes != 0 else { return nil }

        let daysAway = max(1, Int(ceil(secondsAway / 86400)))
        let sign = shiftMinutes > 0 ? "+" : "−"
        let absHours = abs(shiftMinutes) / 60
        let shiftText = absHours > 0 && abs(shiftMinutes) % 60 == 0 ? "\(sign)\(absHours)h" : "\(sign)\(abs(shiftMinutes))m"

        let whenText: String
        if daysAway == 1 {
            whenText = "tomorrow"
        } else if daysAway <= 6 {
            let f = DateFormatter()
            f.locale = Locale(identifier: "en_US_POSIX")
            f.timeZone = timeZone
            f.dateFormat = "EEE"
            whenText = f.string(from: next)
        } else {
            whenText = "in \(daysAway)d"
        }

        return UpcomingDSTTransition(
            date: next,
            daysAway: daysAway,
            shiftMinutes: shiftMinutes,
            summary: "Clocks \(shiftText) \(whenText)"
        )
    }

    public static func copySnippet(
        start: Date,
        end: Date?,
        sourceZone: TimeZone,
        targetZone: TimeZone,
        referenceDate: Date,
        use24Hour: Bool = false
    ) -> String {
        let targetAbbr = abbreviation(for: targetZone, at: start)
        let sourceAbbr = abbreviation(for: sourceZone, at: start)
        let targetTime = end != nil
            ? formatTimeRange(start: start, end: end!, in: targetZone, use24Hour: use24Hour)
            : formatTime(start, in: targetZone, use24Hour: use24Hour)
        let sourceTime = end != nil
            ? formatTimeRange(start: start, end: end!, in: sourceZone, use24Hour: use24Hour)
            : formatTime(start, in: sourceZone, use24Hour: use24Hour)

        let dayLabel = relativeDayLabel(for: start, comparedTo: referenceDate, in: targetZone)
        let prefix: String
        if dayLabel == "Today" {
            prefix = ""
        } else {
            prefix = "\(formatShortDate(start, in: targetZone)), "
        }

        if sourceZone.secondsFromGMT(for: start) == targetZone.secondsFromGMT(for: start) {
            return "\(prefix)\(targetTime) \(targetAbbr)"
        }
        return "\(prefix)\(targetTime) \(targetAbbr) (\(sourceTime) \(sourceAbbr))"
    }

    public static func calendar(in timeZone: TimeZone) -> Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = timeZone
        return cal
    }
}
