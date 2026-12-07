import SwiftUI
import WhenBarCore

struct CityRowView: View {
    @ObservedObject var state: AppState
    let city: CityZone
    let index: Int
    let totalCount: Int
    var onEditNickname: (CityZone) -> Void

    @State private var isHovering = false

    private var isLocal: Bool {
        city.identifier == state.localTimeZone.identifier && index == 0
    }

    var body: some View {
        let date = state.activeDate
        let tz = city.timeZone
        let timeStr = TimeFormatterHelper.formatTime(date, in: tz, use24Hour: state.use24Hour)
        let abbr = TimeFormatterHelper.abbreviation(for: tz, at: date)
        let offset = TimeFormatterHelper.relativeOffsetLabel(from: state.localTimeZone, to: tz, at: date)
        let dayDelta = TimeFormatterHelper.dayDelta(for: date, in: tz, comparedTo: state.localTimeZone)
        let dayBadge = TimeFormatterHelper.dayDeltaBadge(dayDelta)
        let comfort = TimeFormatterHelper.hourComfort(for: date, in: tz)
        let isDST = tz.isDaylightSavingTime(for: date)
        let upcomingDST = TimeFormatterHelper.upcomingDSTTransition(for: tz, after: date, withinDays: 14)

        VStack(spacing: 6) {
            HStack(alignment: .center, spacing: 8) {
                // Flag + City / Metadata
                Text(city.flag)
                    .font(.system(size: 18))

                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: 5) {
                        Text(city.displayTitle)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(1)

                        if isLocal {
                            Text("YOU")
                                .font(.system(size: 9, weight: .bold, design: .rounded))
                                .foregroundStyle(Color.accentColor)
                                .padding(.horizontal, 5)
                                .padding(.vertical, 1)
                                .background(Color.accentColor.opacity(0.14), in: Capsule())
                        }
                    }

                    HStack(spacing: 5) {
                        Text(abbr)
                            .font(.system(size: 10.5, weight: .medium, design: .rounded))
                            .foregroundStyle(.secondary)

                        if !isLocal {
                            Text("·")
                                .foregroundStyle(.quaternary)
                            Text(offset)
                                .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                .foregroundStyle(.secondary)
                        }

                        if isDST {
                            Text("DST")
                                .font(.system(size: 9, weight: .semibold, design: .rounded))
                                .foregroundStyle(.orange)
                                .padding(.horizontal, 4)
                                .padding(.vertical, 0.5)
                                .background(Color.orange.opacity(0.13), in: RoundedRectangle(cornerRadius: 3))
                                .help("Daylight Saving Time is currently active here — already factored in.")
                        }

                        if let upcomingDST {
                            Text(upcomingDST.summary)
                                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                .foregroundStyle(.orange)
                                .lineLimit(1)
                        }
                    }
                }

                Spacer(minLength: 4)

                // Right side: Time + day badge + comfort dot + hover copy button
                HStack(spacing: 6) {
                    if isHovering && !isLocal {
                        Button {
                            let snippet = TimeFormatterHelper.copySnippet(
                                start: date,
                                end: nil,
                                sourceZone: tz,
                                targetZone: state.localTimeZone,
                                referenceDate: state.now,
                                use24Hour: state.use24Hour
                            )
                            state.copyToClipboard(snippet, label: "Copied \(city.city) time")
                        } label: {
                            Image(systemName: "doc.on.doc")
                                .font(.system(size: 11))
                                .foregroundStyle(.secondary)
                                .frame(width: 22, height: 22)
                                .background(Color.primary.opacity(0.07), in: RoundedRectangle(cornerRadius: 6))
                        }
                        .buttonStyle(.plain)
                        .help("Copy \(city.city) ↔ Your time")
                    }

                    VStack(alignment: .trailing, spacing: 1.5) {
                        HStack(spacing: 5) {
                            comfortDot(comfort)
                            Text(timeStr)
                                .font(.system(size: 15, weight: .semibold, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(.primary)
                        }

                        if let dayBadge {
                            Text(dayBadge)
                                .font(.system(size: 10, weight: .semibold, design: .rounded))
                                .foregroundStyle(dayDelta > 0 ? Color.orange : Color.indigo)
                        } else {
                            Text(TimeFormatterHelper.formatShortDate(date, in: tz))
                                .font(.system(size: 10))
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }

            // Interactive 24-hour color-coded strip aligned to YOUR local day
            DayStripView(
                cityTimeZone: tz,
                localTimeZone: state.localTimeZone,
                activeDate: date
            ) { minutes in
                state.setScrubbedMinutes(minutes)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(
                    isLocal
                        ? Color.accentColor.opacity(0.06)
                        : (isHovering ? Color.primary.opacity(0.055) : Color.primary.opacity(0.025))
                )
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isLocal ? Color.accentColor.opacity(0.18) : Color.primary.opacity(0.05), lineWidth: 1)
        )
        .onHover { hovering in
            isHovering = hovering
        }
        .contextMenu {
            Button {
                let snippet = TimeFormatterHelper.copySnippet(
                    start: date,
                    end: nil,
                    sourceZone: tz,
                    targetZone: state.localTimeZone,
                    referenceDate: state.now,
                    use24Hour: state.use24Hour
                )
                state.copyToClipboard(snippet, label: "Copied!")
            } label: {
                Label("Copy Time Comparison", systemImage: "doc.on.doc")
            }

            Button {
                onEditNickname(city)
            } label: {
                Label(city.nickname == nil ? "Add Nickname (e.g. \"Alex\")…" : "Edit Nickname…", systemImage: "tag")
            }

            Button {
                state.pinToMenuBar(city)
            } label: {
                Label("Show in Menu Bar", systemImage: "menubar.rectangle")
            }

            Divider()

            if index > 0 {
                Button {
                    state.moveCity(city, direction: -1)
                } label: {
                    Label("Move Up", systemImage: "arrow.up")
                }
            }
            if index < totalCount - 1 {
                Button {
                    state.moveCity(city, direction: 1)
                } label: {
                    Label("Move Down", systemImage: "arrow.down")
                }
            }

            if totalCount > 1 {
                Divider()
                Button(role: .destructive) {
                    state.removeCity(city)
                } label: {
                    Label("Remove \(city.city)", systemImage: "trash")
                }
            }
        }
    }

    private func comfortDot(_ comfort: HourComfort) -> some View {
        let color: Color = switch comfort {
        case .working: .green
        case .shoulder: .orange
        case .sleeping: .indigo
        }
        return Circle()
            .fill(color)
            .frame(width: 6, height: 6)
            .help(comfort.label)
    }
}

/// Interactive 24-hour visual strip showing working / shoulder / sleeping hours for `cityTimeZone`,
/// horizontally aligned to `localTimeZone`'s 00:00–24:00 day so you can visually line up green bars across cities!
struct DayStripView: View {
    let cityTimeZone: TimeZone
    let localTimeZone: TimeZone
    let activeDate: Date
    let onScrubMinutes: (Int) -> Void

    var body: some View {
        GeometryReader { geo in
            let localCal = TimeFormatterHelper.calendar(in: localTimeZone)
            let localStartOfDay = localCal.startOfDay(for: activeDate)
            let fraction = TimeFormatterHelper.hourFraction(for: activeDate, in: localTimeZone) / 24.0
            let markerX = max(2, min(geo.size.width - 2, geo.size.width * fraction))

            ZStack(alignment: .leading) {
                HStack(spacing: 1.5) {
                    ForEach(0..<24, id: \.self) { localHour in
                        let slotDate = localStartOfDay.addingTimeInterval(Double(localHour) * 3600 + 1800)
                        let comfort = TimeFormatterHelper.hourComfort(for: slotDate, in: cityTimeZone)
                        RoundedRectangle(cornerRadius: 2, style: .continuous)
                            .fill(slotColor(comfort))
                            .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 7)

                // Playhead indicator
                Capsule()
                    .fill(Color.primary)
                    .frame(width: 2.5, height: 13)
                    .shadow(color: .black.opacity(0.25), radius: 1, y: 0.5)
                    .offset(x: markerX - 1.25)
            }
            .frame(height: 13)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        let ratio = max(0, min(1, value.location.x / max(1, geo.size.width)))
                        let rawMinutes = Int((ratio * 24.0 * 60.0).rounded())
                        let snapped = (rawMinutes / 15) * 15
                        onScrubMinutes(snapped)
                    }
            )
        }
        .frame(height: 13)
    }

    private func slotColor(_ comfort: HourComfort) -> Color {
        switch comfort {
        case .working:
            return Color.green.opacity(0.62)
        case .shoulder:
            return Color.orange.opacity(0.42)
        case .sleeping:
            return Color.indigo.opacity(0.22)
        }
    }
}
