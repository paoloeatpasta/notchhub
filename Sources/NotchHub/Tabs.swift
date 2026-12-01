import AppKit
import Foundation
import SwiftUI

// MARK: - File tray

final class TrayStore: ObservableObject {
    static let shared = TrayStore()
    @Published var items: [URL] = []

    private var storageURL: URL {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("NotchHub", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("tray.json")
    }

    func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let urls = try? JSONDecoder().decode([URL].self, from: data) else { return }
        items = urls
    }

    func add(_ urls: [URL]) {
        items.append(contentsOf: urls.filter { !items.contains($0) })
        persist()
    }

    func remove(_ url: URL) {
        items.removeAll { $0 == url }
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: storageURL)
    }
}

enum AirDrop {
    static func share(_ urls: [URL]) {
        NSSharingService(named: .sendViaAirDrop)?.perform(withItems: urls)
    }
}

struct TrayTab: View {
    @ObservedObject var tray: TrayStore

    var body: some View {
        ZStack {
            DropArea { urls in tray.add(urls) }
            VStack(spacing: 8) {
                if !tray.items.isEmpty {
                    HStack {
                        Spacer()
                        Button {
                            AirDrop.share(tray.items)
                        } label: {
                            Label("AirDrop", systemImage: "square.and.arrow.up")
                        }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    }
                    .padding(.horizontal)
                }
                if tray.items.isEmpty {
                    ContentUnavailableView("Trascina qui i file", systemImage: "tray")
                } else {
                    ScrollView {
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 72))], spacing: 10) {
                            ForEach(tray.items, id: \.self) { url in
                                VStack(spacing: 4) {
                                    Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                                        .resizable()
                                        .frame(width: 38, height: 38)
                                    Text(url.lastPathComponent)
                                        .font(.caption2)
                                        .lineLimit(1)
                                        .frame(width: 72)
                                }
                                .onDrag { NSItemProvider(object: url as NSURL) }
                                .contextMenu {
                                    Button("Invia via AirDrop") { AirDrop.share([url]) }
                                    Button("Rimuovi") { tray.remove(url) }
                                }
                            }
                        }
                        .padding(8)
                    }
                }
            }
        }
    }
}

struct DropArea: NSViewRepresentable {
    var onDrop: ([URL]) -> Void

    func makeNSView(context: Context) -> NSView {
        let view = DropView()
        view.onDrop = onDrop
        return view
    }

    func updateNSView(_ nsView: NSView, context: Context) {}

    final class DropView: NSView {
        var onDrop: (([URL]) -> Void)?

        override init(frame frameRect: NSRect) {
            super.init(frame: frameRect)
            registerForDraggedTypes([.fileURL])
        }

        required init?(coder: NSCoder) { fatalError("init(coder:) has not been implemented") }

        override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation { .copy }

        override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
            let urls = sender.draggingPasteboard
                .readObjects(forClasses: [NSURL.self], options: nil) as? [URL] ?? []
            if !urls.isEmpty {
                onDrop?(urls)
                return true
            }
            return false
        }
    }
}

// MARK: - Note e to-do

struct Note: Identifiable, Codable {
    let id: UUID
    var text: String
    var done: Bool
    var date: Date
}

final class NotesStore: ObservableObject {
    static let shared = NotesStore()
    @Published var items: [Note] = []

    private var storageURL: URL {
        let dir = FileManager.default
            .urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
            .appendingPathComponent("NotchHub", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("notes.json")
    }

    func load() {
        guard let data = try? Data(contentsOf: storageURL),
              let notes = try? JSONDecoder().decode([Note].self, from: data) else { return }
        items = notes
    }

    func add(_ text: String) {
        items.insert(Note(id: UUID(), text: text, done: false, date: Date()), at: 0)
        persist()
    }

    func toggle(_ note: Note) {
        if let index = items.firstIndex(where: { $0.id == note.id }) {
            items[index].done.toggle()
            persist()
        }
    }

    func delete(at offsets: IndexSet) {
        items.remove(atOffsets: offsets)
        persist()
    }

    private func persist() {
        guard let data = try? JSONEncoder().encode(items) else { return }
        try? data.write(to: storageURL)
    }
}

struct NotesTab: View {
    @ObservedObject var notes: NotesStore
    @State private var draft = ""

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                TextField("Nuova nota o attività…", text: $draft)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(add)
                Button("Aggiungi") { add() }
                    .disabled(draft.trimmingCharacters(in: .whitespaces).isEmpty)
            }
            List {
                ForEach($notes.items) { $item in
                    HStack {
                        Toggle("", isOn: Binding(
                            get: { item.done },
                            set: { _ in notes.toggle(item) }
                        )).labelsHidden()
                        Text(item.text)
                            .strikethrough(item.done)
                            .foregroundStyle(item.done ? .secondary : .primary)
                    }
                }
                .onDelete { notes.delete(at: $0) }
            }
            .listStyle(.plain)
            .scrollContentBackground(.hidden)
        }
        .padding(.horizontal, 4)
    }

    private func add() {
        let text = draft.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty else { return }
        notes.add(text)
        draft = ""
    }
}

// MARK: - Timer

final class TimerStore: ObservableObject {
    static let shared = TimerStore()
    @Published var remaining: TimeInterval = 25 * 60
    @Published var isRunning = false
    private var timer: Timer?
    private var endDate: Date?

    func startPause() {
        if isRunning {
            timer?.invalidate()
            isRunning = false
        } else {
            isRunning = true
            endDate = Date().addingTimeInterval(remaining)
            timer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: true) { [weak self] _ in
                self?.tick()
            }
        }
    }

    private func tick() {
        guard let endDate else { return }
        remaining = max(0, endDate.timeIntervalSinceNow)
        if remaining <= 0 {
            timer?.invalidate()
            isRunning = false
            NSSound.beep()
        }
    }

    func reset(_ minutes: Int) {
        timer?.invalidate()
        isRunning = false
        remaining = TimeInterval(minutes * 60)
    }
}

struct TimerTab: View {
    @ObservedObject var timer: TimerStore

    var body: some View {
        VStack(spacing: 16) {
            Text(formatted(timer.remaining))
                .font(.system(size: 54, weight: .bold, design: .monospaced))
            HStack(spacing: 10) {
                ForEach([5, 10, 25], id: \.self) { minutes in
                    Button("\(minutes) min") { timer.reset(minutes) }
                        .buttonStyle(.bordered)
                }
            }
            Button(timer.isRunning ? "Pausa" : "Avvia") { timer.startPause() }
                .buttonStyle(.borderedProminent)
                .controlSize(.large)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func formatted(_ value: TimeInterval) -> String {
        String(format: "%02d:%02d", Int(value) / 60, Int(value) % 60)
    }
}

// MARK: - Scorciatoie

enum ShortcutsRunner {
    private static let executable = URL(fileURLWithPath: "/usr/bin/shortcuts")

    static func run(_ name: String) {
        let process = Process()
        process.executableURL = executable
        process.arguments = ["run", name]
        try? process.run()
    }

    static func list() -> [String] {
        let process = Process()
        process.executableURL = executable
        process.arguments = ["list"]
        let pipe = Pipe()
        process.standardOutput = pipe
        guard (try? process.run()) != nil else { return [] }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(data: data, encoding: .utf8)?
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .filter { !$0.isEmpty } ?? []
    }
}
