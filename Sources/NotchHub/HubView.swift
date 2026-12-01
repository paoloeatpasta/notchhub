import SwiftUI

struct HubRootView: View {
    @ObservedObject private var theme = Theme.shared
    @ObservedObject private var panel = PanelConfig.shared

    var body: some View {
        HubView()
            .frame(width: CGFloat(panel.width), height: CGFloat(panel.height))
            .background(theme.light ? Color.white : Color.black)
            .preferredColorScheme(theme.light ? .light : .dark)
    }
}

struct HubView: View {
    @ObservedObject private var panel = PanelConfig.shared
    @StateObject private var media = MediaStore.shared
    @StateObject private var calendar = CalendarStore.shared
    @StateObject private var tray = TrayStore.shared
    @StateObject private var notes = NotesStore.shared
    @StateObject private var timer = TimerStore.shared
    @State private var tab = 0

    private let tabs = ["Media", "Calendario", "Tray", "Note", "Timer", "Sistema"]

    var body: some View {
        VStack(spacing: 10) {
            Picker("", selection: $tab) {
                ForEach(Array(tabs.enumerated()), id: \.offset) { index, name in
                    Text(name).tag(index)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.top, 12)

            ZStack {
                switch tab {
                case 0: MediaTab(media: media)
                case 1: CalendarTab(calendar: calendar)
                case 2: TrayTab(tray: tray)
                case 3: NotesTab(notes: notes)
                case 4: TimerTab(timer: timer)
                default: SystemTab()
                }
            }
            .frame(maxHeight: .infinity)

            ShortcutsBar()
                .padding(.bottom, 10)
        }
        .frame(width: CGFloat(panel.width), height: CGFloat(panel.height))
        .background(Color.clear)
        .foregroundStyle(.primary)
        .onAppear {
            media.start()
            calendar.load()
            tray.load()
            notes.load()
        }
        .animation(.easeInOut(duration: 0.18), value: tab)
    }
}

struct ShortcutsBar: View {
    @State private var names: [String] = []

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 8) {
                ForEach(names, id: \.self) { name in
                    Button(name) { ShortcutsRunner.run(name) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }
        .frame(height: 26)
        .padding(.horizontal)
        .onAppear { names = ShortcutsRunner.list() }
    }
}
