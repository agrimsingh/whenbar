import SwiftUI
import WhenBarCore

struct TimeScrubberView: View {
    @ObservedObject var state: AppState

    var body: some View {
        VStack(spacing: 6) {
            // Day quick-selector + Now reset
            HStack(spacing: 4) {
                dayPill(title: "Today", offset: 0)
                dayPill(title: "Tmrw", offset: 1)

                // Stepper for arbitrary future/past days (great for checking DST flips!)
                HStack(spacing: 2) {
                    Button {
                        state.setDayOffsetFromToday(state.activeDayOffsetFromToday - 1)
                    } label: {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Previous day")

                    Text(TimeFormatterHelper.formatShortDate(state.activeDate, in: state.localTimeZone))
                        .font(.system(size: 11, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .frame(minWidth: 66)

                    Button {
                        state.setDayOffsetFromToday(state.activeDayOffsetFromToday + 1)
                    } label: {
                        Image(systemName: "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .frame(width: 20, height: 20)
                    }
                    .buttonStyle(.plain)
                    .help("Next day")
                }
                .padding(.horizontal, 4)
                .background(Color.primary.opacity(0.05), in: Capsule())

                Spacer(minLength: 0)

                if state.isScrubbing {
                    Button {
                        state.resetToNow()
                    } label: {
                        HStack(spacing: 3) {
                            Circle()
                                .fill(Color.accentColor)
                                .frame(width: 5, height: 5)
                            Text("Now")
                                .font(.system(size: 11, weight: .semibold, design: .rounded))
                        }
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .background(Color.accentColor.opacity(0.14), in: Capsule())
                        .foregroundStyle(Color.accentColor)
                    }
                    .buttonStyle(.plain)
                    .help("Jump back to live time")
                } else {
                    HStack(spacing: 4) {
                        Circle()
                            .fill(Color.green)
                            .frame(width: 6, height: 6)
                        Text("Live")
                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 6)
                }
            }

            // Smooth time slider + quick ±30m nudges
            HStack(spacing: 6) {
                Button {
                    state.nudgeMinutes(-30)
                } label: {
                    Text("−30m")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)

                Slider(
                    value: Binding(
                        get: { Double(state.activeMinutesFromMidnight) },
                        set: { newVal in
                            let snapped = Int((newVal / 15.0).rounded()) * 15
                            state.setScrubbedMinutes(snapped)
                        }
                    ),
                    in: 0...(23 * 60 + 45),
                    step: 15
                )
                .controlSize(.small)

                Button {
                    state.nudgeMinutes(30)
                } label: {
                    Text("+30m")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(Color.primary.opacity(0.04))
        )
    }

    private func dayPill(title: String, offset: Int) -> some View {
        let isSelected = state.activeDayOffsetFromToday == offset
        return Button {
            if offset == 0 && !state.isScrubbing {
                return
            }
            state.setDayOffsetFromToday(offset)
        } label: {
            Text(title)
                .font(.system(size: 11, weight: isSelected ? .semibold : .medium, design: .rounded))
                .foregroundStyle(isSelected ? Color.primary : Color.secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    isSelected ? Color.primary.opacity(0.11) : Color.clear,
                    in: Capsule()
                )
        }
        .buttonStyle(.plain)
    }
}
