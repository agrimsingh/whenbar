import SwiftUI
import WhenBarCore

struct QuickConvertView: View {
    @ObservedObject var state: AppState
    @FocusState private var isInputFocused: Bool

    var body: some View {
        VStack(spacing: 8) {
            searchField

            if let parsed = state.parsedQuery {
                conversionCard(for: parsed)
                    .transition(.opacity.combined(with: .move(edge: .top)))
            } else if !state.query.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                unmatchedHint
            }
        }
        .animation(.easeOut(duration: 0.14), value: state.parsedQuery?.rawQuery)
        .onChange(of: state.focusTrigger) { _, _ in
            isInputFocused = true
        }
        .onChange(of: state.query) { _, _ in
            state.resetQueryModifiers()
        }
        .onAppear {
            isInputFocused = true
        }
    }

    private var searchField: some View {
        HStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(.secondary)

            TextField("Try \"3pm nz\", \"thu 10am sf\", \"2-3pm uk\"…", text: $state.query)
                .textFieldStyle(.plain)
                .font(.system(size: 13.5))
                .focused($isInputFocused)
                .onSubmit {
                    if let parsed = state.parsedQuery {
                        let snippet = buildCopySnippet(for: parsed)
                        state.copyToClipboard(snippet, label: "Copied!")
                    }
                }

            if !state.query.isEmpty {
                Button {
                    state.clearQuery()
                    isInputFocused = true
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(.tertiary)
                }
                .buttonStyle(.plain)
                .help("Clear")
            } else {
                Text("⌥⌘T")
                    .font(.system(size: 10, weight: .medium, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(Color.primary.opacity(0.08), in: RoundedRectangle(cornerRadius: 4))
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.06))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(isInputFocused ? Color.accentColor.opacity(0.45) : Color.primary.opacity(0.08), lineWidth: 1)
        )
    }

    @ViewBuilder
    private func conversionCard(for rawParsed: ParsedTimeQuery) -> some View {
        let displayInfo = resolvedDisplay(for: rawParsed)

        VStack(alignment: .leading, spacing: 10) {
            // Top bar: label + comfort badge
            HStack(alignment: .center, spacing: 6) {
                Text(displayInfo.headlineLabel.uppercased())
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(.secondary)

                Spacer()

                comfortPill(displayInfo.targetComfort)
            }

            // Big glanceable converted time
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(displayInfo.primaryTimeText)
                    .font(.system(size: 28, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.primary)
                    .minimumScaleFactor(0.75)
                    .lineLimit(1)

                Text(displayInfo.targetAbbr)
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)

                Spacer(minLength: 0)

                if let dayBadge = displayInfo.dayBadge {
                    Text(dayBadge)
                        .font(.system(size: 11, weight: .semibold, design: .rounded))
                        .foregroundStyle(dayBadge == "Today" ? Color.secondary : Color.orange)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2.5)
                        .background(
                            (dayBadge == "Today" ? Color.primary.opacity(0.06) : Color.orange.opacity(0.14)),
                            in: Capsule()
                        )
                }
            }

            // Date & source line
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 5) {
                    Text(displayInfo.targetCity.flag)
                    Text("\(displayInfo.targetDateText) · \(displayInfo.targetCity.displayTitle)")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.primary.opacity(0.85))
                }

                if displayInfo.sourceCity.identifier != displayInfo.targetCity.identifier {
                    HStack(spacing: 5) {
                        Text(displayInfo.sourceCity.flag)
                        Text("from \(displayInfo.sourceTimeText) \(displayInfo.sourceAbbr) · \(displayInfo.sourceCity.displayTitle)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(.secondary)
                        Text("(\(displayInfo.offsetText))")
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.tertiary)
                    }
                }
            }

            // Friendly DST auto-adjust notice (the "no DST headaches" feature!)
            if let notice = rawParsed.dstNotice, !state.swapQuickResult {
                VStack(alignment: .leading, spacing: 4) {
                    HStack(alignment: .top, spacing: 6) {
                        Image(systemName: "sun.max.fill")
                            .font(.system(size: 11))
                            .foregroundStyle(.orange)
                            .padding(.top, 1.5)
                        Text(notice.message)
                            .font(.system(size: 11))
                            .foregroundStyle(.primary.opacity(0.82))
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Button {
                        state.useLiteralDST.toggle()
                    } label: {
                        Text(state.useLiteralDST
                             ? "Switch back to real \(notice.activeAbbreviation) local time"
                             : "Actually meant fixed \(notice.typedAbbreviation) (\(notice.literalOffsetLabel))?")
                            .font(.system(size: 10.5, weight: .medium))
                            .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .padding(.leading, 17)
                }
                .padding(8)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.orange.opacity(0.10), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }

            // Action strip
            HStack(spacing: 6) {
                Button {
                    state.copyToClipboard(displayInfo.copyText, label: "Copied!")
                } label: {
                    Label("Copy", systemImage: "doc.on.doc")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(CompactPillButtonStyle(prominent: true))

                if displayInfo.sourceCity.identifier != displayInfo.targetCity.identifier {
                    Button {
                        state.swapQuickResult.toggle()
                    } label: {
                        Label("Swap", systemImage: "arrow.left.arrow.right")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(CompactPillButtonStyle())
                    .help("Flip conversion direction")
                }

                if rawParsed.isAmbiguousMeridiem {
                    Button {
                        state.flipAmbiguousMeridiem.toggle()
                    } label: {
                        Text("AM ⇄ PM")
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                    }
                    .buttonStyle(CompactPillButtonStyle())
                    .help("Flip between AM and PM")
                }

                Button {
                    state.previewDate = displayInfo.effectiveStart
                    state.clearQuery()
                } label: {
                    Label("Check all", systemImage: "slider.horizontal.3")
                        .font(.system(size: 11.5, weight: .medium))
                }
                .buttonStyle(CompactPillButtonStyle())
                .help("Preview this time across all your pinned cities")

                Spacer(minLength: 0)

                if rawParsed.isZoneOnlyLookup && !state.isPinned(rawParsed.sourceCity) {
                    Button {
                        state.addCity(rawParsed.sourceCity)
                    } label: {
                        Label("Pin", systemImage: "pin")
                            .font(.system(size: 11.5, weight: .medium))
                    }
                    .buttonStyle(CompactPillButtonStyle())
                }
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(Color.accentColor.opacity(0.08))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(Color.accentColor.opacity(0.22), lineWidth: 1)
        )
    }

    private var unmatchedHint: some View {
        HStack(spacing: 6) {
            Image(systemName: "sparkles")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            Text("Try \"3pm nz\", \"9:30am sf\", \"tomorrow 4pm uk\", or \"10am to nz\"")
                .font(.system(size: 11.5))
                .foregroundStyle(.secondary)
            Spacer()
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 7)
        .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))
    }

    private func comfortPill(_ comfort: HourComfort) -> some View {
        let (icon, color): (String, Color) = switch comfort {
        case .working: ("sun.max.fill", .green)
        case .shoulder: ("sunrise.fill", .orange)
        case .sleeping: ("moon.stars.fill", .indigo)
        }
        return HStack(spacing: 3) {
            Image(systemName: icon)
                .font(.system(size: 9.5))
            Text(comfort.label)
                .font(.system(size: 10, weight: .semibold, design: .rounded))
        }
        .foregroundStyle(color)
        .padding(.horizontal, 6)
        .padding(.vertical, 2.5)
        .background(color.opacity(0.14), in: Capsule())
    }

    // MARK: - Display Model Resolution

    private struct ResolvedDisplay {
        let headlineLabel: String
        let primaryTimeText: String
        let targetAbbr: String
        let targetDateText: String
        let targetCity: CityZone
        let targetComfort: HourComfort
        let dayBadge: String?
        let sourceCity: CityZone
        let sourceTimeText: String
        let sourceAbbr: String
        let offsetText: String
        let effectiveStart: Date
        let copyText: String
    }

    private func resolvedDisplay(for parsed: ParsedTimeQuery) -> ResolvedDisplay {
        let sourceCity: CityZone
        let targetCity: CityZone
        let startDate: Date
        let endDate: Date?

        if parsed.isZoneOnlyLookup {
            // Show the looked-up zone's current time prominently!
            sourceCity = parsed.targetCity
            targetCity = parsed.sourceCity
            startDate = parsed.startDate
            endDate = nil
        } else if state.swapQuickResult {
            // Re-interpret the same wall hour/minute as if it were in targetCity, converting to sourceCity!
            sourceCity = parsed.targetCity
            targetCity = parsed.sourceCity

            let origCal = TimeFormatterHelper.calendar(in: parsed.sourceCity.timeZone)
            let newCal = TimeFormatterHelper.calendar(in: sourceCity.timeZone)
            let comps = origCal.dateComponents([.year, .month, .day, .hour, .minute], from: parsed.startDate)
            let swappedStart = newCal.date(from: comps) ?? parsed.startDate
            startDate = swappedStart
            if let origEnd = parsed.endDate {
                let dur = origEnd.timeIntervalSince(parsed.startDate)
                endDate = swappedStart.addingTimeInterval(dur)
            } else {
                endDate = nil
            }
        } else {
            sourceCity = parsed.sourceCity
            targetCity = parsed.targetCity
            if state.useLiteralDST, let notice = parsed.dstNotice {
                startDate = notice.literalDate
                endDate = notice.literalEndDate
            } else {
                startDate = parsed.startDate
                endDate = parsed.endDate
            }
        }

        let targetTZ = targetCity.timeZone
        let sourceTZ = sourceCity.timeZone

        let primaryTimeText: String
        if let end = endDate {
            primaryTimeText = TimeFormatterHelper.formatTimeRange(
                start: startDate,
                end: end,
                in: targetTZ,
                use24Hour: state.use24Hour
            )
        } else {
            primaryTimeText = TimeFormatterHelper.formatTime(
                startDate,
                in: targetTZ,
                use24Hour: state.use24Hour
            )
        }

        let sourceTimeText: String
        if let end = endDate {
            sourceTimeText = TimeFormatterHelper.formatTimeRange(
                start: startDate,
                end: end,
                in: sourceTZ,
                use24Hour: state.use24Hour
            )
        } else {
            sourceTimeText = TimeFormatterHelper.formatTime(
                startDate,
                in: sourceTZ,
                use24Hour: state.use24Hour
            )
        }

        let isLocalTarget = targetTZ.identifier == state.localTimeZone.identifier
        let headlineLabel: String
        if parsed.isZoneOnlyLookup {
            headlineLabel = "Right now in \(targetCity.city)"
        } else if isLocalTarget {
            headlineLabel = "Your time"
        } else {
            headlineLabel = "In \(targetCity.displayTitle)"
        }

        let dayBadge = TimeFormatterHelper.relativeDayLabel(
            for: startDate,
            comparedTo: state.now,
            in: targetTZ
        )

        let sourceAbbr: String
        if state.useLiteralDST, let notice = parsed.dstNotice, !state.swapQuickResult {
            sourceAbbr = notice.typedAbbreviation
        } else {
            sourceAbbr = TimeFormatterHelper.abbreviation(for: sourceTZ, at: startDate)
        }

        let targetAbbr = TimeFormatterHelper.abbreviation(for: targetTZ, at: startDate)
        let offsetText = TimeFormatterHelper.plainOffsetDescription(from: targetTZ, to: sourceTZ, at: startDate)

        let copyText = TimeFormatterHelper.copySnippet(
            start: startDate,
            end: endDate,
            sourceZone: sourceTZ,
            targetZone: targetTZ,
            referenceDate: state.now,
            use24Hour: state.use24Hour
        )

        return ResolvedDisplay(
            headlineLabel: headlineLabel,
            primaryTimeText: primaryTimeText,
            targetAbbr: targetAbbr,
            targetDateText: TimeFormatterHelper.formatShortDate(startDate, in: targetTZ),
            targetCity: targetCity,
            targetComfort: TimeFormatterHelper.hourComfort(for: startDate, in: targetTZ),
            dayBadge: dayBadge,
            sourceCity: sourceCity,
            sourceTimeText: sourceTimeText,
            sourceAbbr: sourceAbbr,
            offsetText: offsetText,
            effectiveStart: startDate,
            copyText: copyText
        )
    }

    private func buildCopySnippet(for parsed: ParsedTimeQuery) -> String {
        resolvedDisplay(for: parsed).copyText
    }
}

struct CompactPillButtonStyle: ButtonStyle {
    var prominent: Bool = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .padding(.horizontal, 9)
            .padding(.vertical, 4.5)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(prominent ? Color.accentColor : Color.primary.opacity(0.07))
                    .opacity(configuration.isPressed ? 0.75 : 1.0)
            )
            .foregroundStyle(prominent ? Color.white : Color.primary)
    }
}
