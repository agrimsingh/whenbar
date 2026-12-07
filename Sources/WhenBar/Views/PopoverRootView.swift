import AppKit
import SwiftUI
import WhenBarCore

struct PopoverRootView: View {
    @ObservedObject var state: AppState
    @State private var showingAddCity = false
    @State private var editingNicknameCity: CityZone? = nil
    @State private var nicknameDraft: String = ""

    var body: some View {
        ZStack(alignment: .bottom) {
            if showingAddCity {
                AddCitySheetView(state: state, isPresented: $showingAddCity)
            } else {
                mainContent
            }

            // Inline nickname editor overlay
            if let editingCity = editingNicknameCity {
                nicknameModal(for: editingCity)
                    .transition(.opacity.combined(with: .scale(scale: 0.96)))
            }

            // Transient toast banner
            if let toast = state.toastMessage {
                HStack(spacing: 5) {
                    Image(systemName: "checkmark.circle.fill")
                        .font(.system(size: 11.5))
                        .foregroundStyle(.green)
                    Text(toast)
                        .font(.system(size: 11.5, weight: .semibold, design: .rounded))
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(.regularMaterial, in: Capsule())
                .overlay(Capsule().strokeBorder(Color.primary.opacity(0.12), lineWidth: 1))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
                .padding(.bottom, 44)
                .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(.easeOut(duration: 0.16), value: state.toastMessage)
        .animation(.easeOut(duration: 0.14), value: editingNicknameCity?.id)
        .frame(width: 392, height: 550)
    }

    private var mainContent: some View {
        VStack(spacing: 0) {
            VStack(spacing: 10) {
                QuickConvertView(state: state)
                TimeScrubberView(state: state)
            }
            .padding(.horizontal, 12)
            .padding(.top, 12)
            .padding(.bottom, 8)

            // Legend row for 24h bars
            HStack(spacing: 10) {
                Text("YOUR ZONES")
                    .font(.system(size: 10, weight: .semibold, design: .rounded))
                    .tracking(0.5)
                    .foregroundStyle(.tertiary)

                Spacer()

                legendDot(color: .green.opacity(0.75), text: "9–6")
                legendDot(color: .orange.opacity(0.65), text: "Early/Eve")
                legendDot(color: .indigo.opacity(0.45), text: "Night")
            }
            .padding(.horizontal, 14)
            .padding(.bottom, 5)

            // Scrollable pinned city rows
            ScrollView {
                VStack(spacing: 6) {
                    ForEach(Array(state.pinnedCities.enumerated()), id: \.element.id) { idx, city in
                        CityRowView(
                            state: state,
                            city: city,
                            index: idx,
                            totalCount: state.pinnedCities.count
                        ) { target in
                            nicknameDraft = target.nickname ?? ""
                            editingNicknameCity = target
                        }
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.bottom, 10)
            }
            .scrollIndicators(.hidden)

            Divider()

            footerBar
        }
    }

    private func legendDot(color: Color, text: String) -> some View {
        HStack(spacing: 3) {
            RoundedRectangle(cornerRadius: 1.5)
                .fill(color)
                .frame(width: 8, height: 5)
            Text(text)
                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                .foregroundStyle(.tertiary)
        }
    }

    private var footerBar: some View {
        HStack(spacing: 8) {
            Button {
                showingAddCity = true
            } label: {
                Label("Add City", systemImage: "plus")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(CompactPillButtonStyle())

            Button {
                state.copyAllPinnedSummary()
            } label: {
                Label("Copy All", systemImage: "doc.on.doc")
                    .font(.system(size: 11.5, weight: .medium))
            }
            .buttonStyle(CompactPillButtonStyle())
            .help("Copy all pinned cities at the selected time")

            Spacer()

            Button {
                state.use24Hour.toggle()
            } label: {
                Text(state.use24Hour ? "24h" : "12h")
                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 4)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            }
            .buttonStyle(.plain)
            .help("Toggle 12-hour / 24-hour clock")

            Menu {
                Section("Menu Bar Display") {
                    Button {
                        state.menuBarStyle = .iconOnly
                    } label: {
                        menuCheckLabel("Icon Only", checked: state.menuBarStyle == .iconOnly)
                    }
                    Button {
                        state.menuBarStyle = .iconAndLocalTime
                    } label: {
                        menuCheckLabel("Icon + Your Time", checked: state.menuBarStyle == .iconAndLocalTime)
                    }
                    if let other = state.pinnedCities.first(where: { $0.id == state.menuBarCityId })
                        ?? state.pinnedCities.first(where: { $0.identifier != state.localTimeZone.identifier }) {
                        Button {
                            state.pinToMenuBar(other)
                        } label: {
                            menuCheckLabel("Icon + \(other.displayTitle)", checked: state.menuBarStyle == .iconAndPinnedCity)
                        }
                    }
                }

                Divider()

                Toggle("Launch at Login", isOn: Binding(
                    get: { state.launchAtLogin },
                    set: { state.toggleLaunchAtLogin($0) }
                ))

                Divider()

                Text("Shortcut: ⌥⌘T (Option+Cmd+T)")
                Text("Right-click any city to set a nickname")

                Divider()

                Button("Quit WhenBar") {
                    NSApp.terminate(nil)
                }
                .keyboardShortcut("q")
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 12.5))
                    .foregroundStyle(.secondary)
                    .frame(width: 26, height: 24)
                    .background(Color.primary.opacity(0.06), in: RoundedRectangle(cornerRadius: 6))
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    @ViewBuilder
    private func menuCheckLabel(_ title: String, checked: Bool) -> some View {
        if checked {
            Label(title, systemImage: "checkmark")
        } else {
            Text(title)
        }
    }

    private func nicknameModal(for city: CityZone) -> some View {
        ZStack {
            Color.black.opacity(0.32)
                .ignoresSafeArea()
                .onTapGesture {
                    editingNicknameCity = nil
                }

            VStack(alignment: .leading, spacing: 10) {
                Text("Nickname for \(city.flag) \(city.city)")
                    .font(.system(size: 13, weight: .semibold))
                Text("Add a person or team name (like \"Alex\") so you can type \"3pm alex\" in the quick bar.")
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)

                TextField("e.g. Alex, London Team…", text: $nicknameDraft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit {
                        state.updateNickname(for: city, nickname: nicknameDraft)
                        editingNicknameCity = nil
                    }

                HStack {
                    if city.nickname != nil {
                        Button("Clear") {
                            state.updateNickname(for: city, nickname: nil)
                            editingNicknameCity = nil
                        }
                        .foregroundStyle(.red)
                    }
                    Spacer()
                    Button("Cancel") {
                        editingNicknameCity = nil
                    }
                    Button("Save") {
                        state.updateNickname(for: city, nickname: nicknameDraft)
                        editingNicknameCity = nil
                    }
                    .keyboardShortcut(.defaultAction)
                }
                .font(.system(size: 12))
            }
            .padding(14)
            .frame(width: 300)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 12).strokeBorder(Color.primary.opacity(0.14), lineWidth: 1))
            .shadow(color: .black.opacity(0.28), radius: 18, y: 6)
        }
    }
}
