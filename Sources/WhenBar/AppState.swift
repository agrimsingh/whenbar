import AppKit
import Combine
import Foundation
import WhenBarCore

public enum MenuBarStyle: String, Codable, CaseIterable, Sendable {
    case iconOnly
    case iconAndLocalTime
    case iconAndPinnedCity
}

@MainActor
final class AppState: ObservableObject {
    private static let pinnedKey = "whenbar.pinnedCities.v1"
    private static let use24HourKey = "whenbar.use24Hour.v1"
    private static let menuBarStyleKey = "whenbar.menuBarStyle.v1"
    private static let menuBarCityIdKey = "whenbar.menuBarCityId.v1"

    @Published var pinnedCities: [CityZone] {
        didSet { savePinnedCities() }
    }
    @Published var query: String = ""
    @Published var use24Hour: Bool {
        didSet { UserDefaults.standard.set(use24Hour, forKey: Self.use24HourKey) }
    }
    @Published var menuBarStyle: MenuBarStyle {
        didSet {
            UserDefaults.standard.set(menuBarStyle.rawValue, forKey: Self.menuBarStyleKey)
            onMenuBarNeedsUpdate?()
        }
    }
    @Published var menuBarCityId: String? {
        didSet {
            UserDefaults.standard.set(menuBarCityId, forKey: Self.menuBarCityIdKey)
            onMenuBarNeedsUpdate?()
        }
    }

    /// Live wall clock updated every 15 seconds.
    @Published var now: Date = Date()
    /// When non-nil, the user is scrubbing / previewing a specific timestamp.
    @Published var previewDate: Date? = nil
    /// Whether the user clicked the "Swap" button on the quick conversion result.
    @Published var swapQuickResult: Bool = false
    /// Whether the user opted to use literal fixed offset instead of auto-adjusted DST.
    @Published var useLiteralDST: Bool = false
    /// Whether the user flipped AM/PM on an ambiguous bare-hour query.
    @Published var flipAmbiguousMeridiem: Bool = false
    /// Focus trigger bumped whenever the popover opens.
    @Published var focusTrigger: UUID = UUID()
    /// Transient toast message (e.g. "Copied!").
    @Published var toastMessage: String? = nil
    /// Launch at login state synced with LaunchAgent plist.
    @Published var launchAtLogin: Bool = false

    var onMenuBarNeedsUpdate: (() -> Void)?

    private var timer: Timer?
    private var toastTask: Task<Void, Never>?

    var localTimeZone: TimeZone { .current }

    var activeDate: Date {
        previewDate ?? now
    }

    var isScrubbing: Bool {
        previewDate != nil
    }

    var parsedQuery: ParsedTimeQuery? {
        guard !query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
            return nil
        }
        guard var parsed = TimeParser.parse(
            query,
            referenceDate: now,
            localTimeZone: localTimeZone,
            pinnedCities: pinnedCities
        ) else {
            return nil
        }
        if flipAmbiguousMeridiem && parsed.isAmbiguousMeridiem {
            parsed = parsed.flippingMeridiem()
        }
        return parsed
    }

    init() {
        let defaults = UserDefaults.standard
        self.use24Hour = defaults.bool(forKey: Self.use24HourKey)
        self.menuBarStyle = MenuBarStyle(rawValue: defaults.string(forKey: Self.menuBarStyleKey) ?? "") ?? .iconOnly
        self.menuBarCityId = defaults.string(forKey: Self.menuBarCityIdKey)

        if let data = defaults.data(forKey: Self.pinnedKey),
           let decoded = try? JSONDecoder().decode([CityZone].self, from: data),
           !decoded.isEmpty {
            self.pinnedCities = decoded
        } else {
            self.pinnedCities = WorldDirectory.defaultPinned(localTimeZone: .current)
        }

        self.launchAtLogin = LaunchAgentManager.isEnabled()
        startClock()
    }

    private func startClock() {
        timer = Timer.scheduledTimer(withTimeInterval: 15, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.now = Date()
                self?.onMenuBarNeedsUpdate?()
            }
        }
    }

    func onPopoverOpen() {
        now = Date()
        focusTrigger = UUID()
    }

    func clearQuery() {
        query = ""
        swapQuickResult = false
        useLiteralDST = false
        flipAmbiguousMeridiem = false
    }

    func resetQueryModifiers() {
        swapQuickResult = false
        useLiteralDST = false
        flipAmbiguousMeridiem = false
    }

    // MARK: - Scrubber Helpers

    func resetToNow() {
        previewDate = nil
    }

    /// Sets the preview time to `minutesFromMidnight` on the currently active local calendar day.
    func setScrubbedMinutes(_ minutesFromMidnight: Int) {
        let clamped = max(0, min(23 * 60 + 45, minutesFromMidnight))
        let cal = TimeFormatterHelper.calendar(in: localTimeZone)
        let baseDay = cal.startOfDay(for: activeDate)
        if let updated = cal.date(byAdding: .minute, value: clamped, to: baseDay) {
            previewDate = updated
        }
    }

    func nudgeMinutes(_ delta: Int) {
        let base = activeDate
        // Snap slightly to 15m boundary if jumping from live time
        if previewDate == nil {
            let cal = TimeFormatterHelper.calendar(in: localTimeZone)
            let minute = cal.component(.minute, from: base)
            let roundedMinute = (minute / 15) * 15
            var comps = cal.dateComponents([.year, .month, .day, .hour], from: base)
            comps.minute = roundedMinute
            comps.second = 0
            if let snapped = cal.date(from: comps) {
                previewDate = snapped.addingTimeInterval(Double(delta) * 60)
                return
            }
        }
        previewDate = base.addingTimeInterval(Double(delta) * 60)
    }

    func setDayOffsetFromToday(_ days: Int) {
        let cal = TimeFormatterHelper.calendar(in: localTimeZone)
        let todayStart = cal.startOfDay(for: now)
        guard let targetDay = cal.date(byAdding: .day, value: days, to: todayStart) else { return }

        let currentComps = cal.dateComponents([.hour, .minute], from: activeDate)
        var newComps = cal.dateComponents([.year, .month, .day], from: targetDay)
        newComps.hour = currentComps.hour
        newComps.minute = currentComps.minute
        newComps.second = 0
        if let updated = cal.date(from: newComps) {
            if days == 0 && previewDate == nil {
                return
            }
            previewDate = updated
        }
    }

    var activeMinutesFromMidnight: Int {
        let cal = TimeFormatterHelper.calendar(in: localTimeZone)
        let h = cal.component(.hour, from: activeDate)
        let m = cal.component(.minute, from: activeDate)
        return h * 60 + m
    }

    var activeDayOffsetFromToday: Int {
        let cal = TimeFormatterHelper.calendar(in: localTimeZone)
        let startToday = cal.startOfDay(for: now)
        let startActive = cal.startOfDay(for: activeDate)
        return cal.dateComponents([.day], from: startToday, to: startActive).day ?? 0
    }

    // MARK: - City Management

    func isPinned(_ city: CityZone) -> Bool {
        pinnedCities.contains(where: { $0.identifier == city.identifier && $0.city == city.city })
    }

    func addCity(_ city: CityZone, nickname: String? = nil) {
        var entry = city
        let trimmedNick = nickname?.trimmingCharacters(in: .whitespacesAndNewlines)
        entry.nickname = (trimmedNick?.isEmpty == false) ? trimmedNick : nil

        if let idx = pinnedCities.firstIndex(where: { $0.id == entry.id }) {
            pinnedCities[idx] = entry
        } else {
            pinnedCities.append(entry)
        }
        showToast("Pinned \(entry.displayTitle)")
    }

    func removeCity(_ city: CityZone) {
        // Keep at least 1 city
        guard pinnedCities.count > 1 else { return }
        pinnedCities.removeAll { $0.id == city.id }
        if menuBarCityId == city.id {
            menuBarCityId = nil
            if menuBarStyle == .iconAndPinnedCity {
                menuBarStyle = .iconOnly
            }
        }
    }

    func updateNickname(for city: CityZone, nickname: String?) {
        guard let idx = pinnedCities.firstIndex(where: { $0.id == city.id }) else { return }
        let trimmed = nickname?.trimmingCharacters(in: .whitespacesAndNewlines)
        pinnedCities[idx].nickname = (trimmed?.isEmpty == false) ? trimmed : nil
    }

    func moveCity(_ city: CityZone, direction: Int) {
        guard let idx = pinnedCities.firstIndex(where: { $0.id == city.id }) else { return }
        let dest = idx + direction
        guard dest >= 0 && dest < pinnedCities.count else { return }
        let item = pinnedCities.remove(at: idx)
        pinnedCities.insert(item, at: dest)
    }

    func pinToMenuBar(_ city: CityZone) {
        menuBarCityId = city.id
        menuBarStyle = .iconAndPinnedCity
        showToast("Showing \(city.city) in menu bar")
    }

    // MARK: - Clipboard & Toast

    func copyToClipboard(_ text: String, label: String = "Copied") {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
        showToast(label)
    }

    func copyAllPinnedSummary() {
        let date = activeDate
        let lines = pinnedCities.prefix(6).map { city in
            let tz = city.timeZone
            let time = TimeFormatterHelper.formatTime(date, in: tz, use24Hour: use24Hour)
            let abbr = TimeFormatterHelper.abbreviation(for: tz, at: date)
            let dateStr = TimeFormatterHelper.formatShortDate(date, in: tz)
            return "\(city.displayTitle): \(time) \(abbr) (\(dateStr))"
        }
        copyToClipboard(lines.joined(separator: "\n"), label: "Copied schedule")
    }

    func showToast(_ message: String) {
        toastMessage = message
        toastTask?.cancel()
        toastTask = Task {
            try? await Task.sleep(for: .seconds(1.6))
            if !Task.isCancelled {
                toastMessage = nil
            }
        }
    }

    func toggleLaunchAtLogin(_ enabled: Bool) {
        let success = LaunchAgentManager.setEnabled(enabled)
        if success {
            launchAtLogin = enabled
            showToast(enabled ? "Starts at login" : "Removed from login")
        } else {
            launchAtLogin = LaunchAgentManager.isEnabled()
            showToast("Could not update login item")
        }
    }

    func menuBarTitle() -> String {
        switch menuBarStyle {
        case .iconOnly:
            return ""
        case .iconAndLocalTime:
            return " " + TimeFormatterHelper.formatCompactTime(now, in: localTimeZone, use24Hour: use24Hour)
        case .iconAndPinnedCity:
            let city = pinnedCities.first(where: { $0.id == menuBarCityId })
                ?? pinnedCities.first(where: { $0.identifier != localTimeZone.identifier })
                ?? pinnedCities.first
            guard let city else { return "" }
            let time = TimeFormatterHelper.formatCompactTime(now, in: city.timeZone, use24Hour: use24Hour)
            let shortLabel = city.nickname ?? String(city.city.prefix(3)).uppercased()
            return " \(shortLabel) \(time)"
        }
    }

    private func savePinnedCities() {
        if let data = try? JSONEncoder().encode(pinnedCities) {
            UserDefaults.standard.set(data, forKey: Self.pinnedKey)
        }
    }
}

enum LaunchAgentManager {
    private static let label = "com.whenbar.app"

    private static var plistURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/LaunchAgents/\(label).plist")
    }

    static func isEnabled() -> Bool {
        FileManager.default.fileExists(atPath: plistURL.path)
    }

    @discardableResult
    static func setEnabled(_ enabled: Bool) -> Bool {
        if !enabled {
            do {
                if FileManager.default.fileExists(atPath: plistURL.path) {
                    try FileManager.default.removeItem(at: plistURL)
                }
                return true
            } catch {
                return false
            }
        }

        let appPath = Bundle.main.bundlePath
        let execPath: String
        if appPath.hasSuffix(".app") {
            execPath = Bundle.main.executablePath ?? (appPath + "/Contents/MacOS/WhenBar")
        } else {
            execPath = CommandLine.arguments[0]
        }

        let plist: [String: Any] = [
            "Label": label,
            "ProgramArguments": [execPath],
            "RunAtLoad": true,
            "KeepAlive": false
        ]

        do {
            try FileManager.default.createDirectory(
                at: plistURL.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            let data = try PropertyListSerialization.data(fromPropertyList: plist, format: .xml, options: 0)
            try data.write(to: plistURL, options: .atomic)
            return true
        } catch {
            return false
        }
    }
}
