import Foundation
import EventKit

struct CalendarContextProvider {
    func snapshot() async -> CalendarEventSnapshot? {
        await snapshotWithHealth().event
    }

    func snapshotWithHealth() async -> CalendarContextResult {
        let store = EKEventStore()
        let status = EKEventStore.authorizationStatus(for: .event)
        if status == .denied || status == .restricted {
            return CalendarContextResult(event: CalendarEventSnapshot(title: "未授权日历", time: "--", minutesLeft: nil, calendarName: nil, permissionWarning: "Calendar access denied"), status: status == .denied ? .denied : .restricted)
        }
        if status == .notDetermined {
            let granted: Bool
            if #available(macOS 14.0, *) {
                granted = (try? await store.requestFullAccessToEvents()) ?? false
            } else {
                granted = (try? await store.requestAccess(to: .event)) ?? false
            }
            guard granted else {
                return CalendarContextResult(event: CalendarEventSnapshot(title: "未授权日历", time: "--", minutesLeft: nil, calendarName: nil, permissionWarning: "Calendar access not granted"), status: .denied)
            }
        }

        let now = Date()
        let end = Calendar.current.date(byAdding: .hour, value: 24, to: now) ?? now.addingTimeInterval(86400)
        let predicate = store.predicateForEvents(withStart: now, end: end, calendars: nil)
        guard let event = store.events(matching: predicate)
            .filter({ !$0.isAllDay && $0.endDate > now })
            .sorted(by: { $0.startDate < $1.startDate })
            .first else { return CalendarContextResult(event: nil, status: .authorized) }

        let minutes = max(0, Int(event.startDate.timeIntervalSince(now) / 60))
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm"
        return CalendarContextResult(event: CalendarEventSnapshot(title: event.title ?? "Calendar event", time: formatter.string(from: event.startDate), minutesLeft: minutes, calendarName: event.calendar.title, permissionWarning: nil), status: .authorized)
    }
}
