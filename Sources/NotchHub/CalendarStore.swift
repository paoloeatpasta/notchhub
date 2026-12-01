import EventKit
import Foundation
import SwiftUI

final class CalendarStore: ObservableObject {
    static let shared = CalendarStore()
    private let store = EKEventStore()
    @Published var events: [EKEvent] = []

    func load() {
        if #available(macOS 14.0, *) {
            store.requestFullAccessToEvents { [weak self] granted, _ in
                DispatchQueue.main.async {
                    if granted { self?.fetchToday() }
                }
            }
        } else {
            store.requestAccess(to: .event) { [weak self] granted, _ in
                DispatchQueue.main.async {
                    if granted { self?.fetchToday() }
                }
            }
        }
    }

    private func fetchToday() {
        let calendar = Calendar.current
        let start = calendar.startOfDay(for: Date())
        guard let end = calendar.date(byAdding: .day, value: 1, to: start) else { return }
        let predicate = store.predicateForEvents(withStart: start, end: end, calendars: nil)
        events = store.events(matching: predicate)
            .sorted { ($0.startDate ?? .distantPast) < ($1.startDate ?? .distantPast) }
    }
}

struct CalendarTab: View {
    @ObservedObject var calendar: CalendarStore

    var body: some View {
        List(calendar.events, id: \.eventIdentifier) { event in
            VStack(alignment: .leading, spacing: 2) {
                Text(event.title ?? "Evento").font(.subheadline)
                if let start = event.startDate {
                    Text(start, style: .time)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .listStyle(.plain)
        .scrollContentBackground(.hidden)
        .overlay {
            if calendar.events.isEmpty {
                ContentUnavailableView("Nessun evento oggi", systemImage: "calendar")
            }
        }
    }
}
