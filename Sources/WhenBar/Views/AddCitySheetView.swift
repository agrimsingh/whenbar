import SwiftUI
import WhenBarCore

struct AddCitySheetView: View {
    @ObservedObject var state: AppState
    @Binding var isPresented: Bool

    @State private var searchText: String = ""
    @State private var nicknameText: String = ""
    @State private var selectedCity: CityZone? = nil
    @FocusState private var isSearchFocused: Bool

    private var results: [CityZone] {
        WorldDirectory.search(searchText)
    }

    var body: some View {
        VStack(spacing: 10) {
            // Header
            HStack {
                Button {
                    isPresented = false
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "chevron.left")
                            .font(.system(size: 11, weight: .semibold))
                        Text("Back")
                            .font(.system(size: 12, weight: .medium))
                    }
                }
                .buttonStyle(.plain)
                .foregroundStyle(Color.accentColor)

                Spacer()

                Text("Add City or Country")
                    .font(.system(size: 13, weight: .semibold))

                Spacer()

                // Balance spacing
                Text("Back").opacity(0).font(.system(size: 12))
            }

            // Search box
            HStack(spacing: 6) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundStyle(.secondary)
                TextField("Search city, country, or code (e.g. NZ, Tokyo, PST)…", text: $searchText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                    .focused($isSearchFocused)
                if !searchText.isEmpty {
                    Button { searchText = "" } label: {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundStyle(.tertiary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 7)
            .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 8))

            // Optional nickname box
            HStack(spacing: 6) {
                Image(systemName: "tag")
                    .font(.system(size: 11.5))
                    .foregroundStyle(.secondary)
                TextField("Optional nickname (e.g. \"Alex\" → type \"3pm alex\")", text: $nicknameText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
            }
            .padding(.horizontal, 9)
            .padding(.vertical, 6)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8))

            // Results list
            ScrollView {
                LazyVStack(spacing: 3) {
                    ForEach(results) { city in
                        let alreadyPinned = state.isPinned(city)
                        let tz = city.timeZone
                        let nowStr = TimeFormatterHelper.formatTime(state.now, in: tz, use24Hour: state.use24Hour)
                        let offset = TimeFormatterHelper.relativeOffsetLabel(from: state.localTimeZone, to: tz, at: state.now)

                        Button {
                            state.addCity(city, nickname: nicknameText)
                            isPresented = false
                        } label: {
                            HStack(spacing: 8) {
                                Text(city.flag)
                                    .font(.system(size: 16))
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(city.city)
                                        .font(.system(size: 12.5, weight: .semibold))
                                        .foregroundStyle(.primary)
                                    Text("\(city.country) · \(TimeFormatterHelper.abbreviation(for: tz, at: state.now)) (\(offset))")
                                        .font(.system(size: 10.5))
                                        .foregroundStyle(.secondary)
                                }
                                Spacer()
                                Text(nowStr)
                                    .font(.system(size: 12, weight: .medium, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(.secondary)

                                Image(systemName: alreadyPinned ? "checkmark.circle.fill" : "plus.circle.fill")
                                    .font(.system(size: 14))
                                    .foregroundStyle(alreadyPinned ? Color.green : Color.accentColor)
                            }
                            .padding(.horizontal, 8)
                            .padding(.vertical, 6)
                            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .onAppear {
            isSearchFocused = true
        }
    }
}
