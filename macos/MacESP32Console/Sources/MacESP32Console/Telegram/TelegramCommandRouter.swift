import Foundation

struct TelegramCommandRouter {
    func parse(_ text: String) -> TelegramCommand {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed == "/help" { return .help }
        if trimmed == "/status" { return .status }
        if trimmed == "/device" { return .device }
        if trimmed == "/wake" || trimmed == "/screen_on" { return .wake }
        if trimmed == "/screen_off" { return .screenOff }
        if trimmed == "/repair" { return .repair }
        if trimmed == "/music" { return .music }
        if trimmed == "/calendar" { return .calendar }
        if trimmed == "/ota" { return .ota }
        if trimmed == "/auto on" { return .auto(true) }
        if trimmed == "/auto off" { return .auto(false) }
        if trimmed.hasPrefix("/mode") {
            let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
            return .mode(parts.count > 1 ? parts[1] : nil)
        }
        if trimmed.hasPrefix("/scene ") {
            return .scene(String(trimmed.dropFirst(7)).trimmingCharacters(in: .whitespacesAndNewlines))
        }
        if trimmed.hasPrefix("/quiet") {
            let parts = trimmed.split(separator: " ", maxSplits: 1).map(String.init)
            return .quiet(parts.count > 1 ? (Int(parts[1]) ?? 30) : 30)
        }
        if trimmed.hasPrefix("/show ") {
            return .show(String(trimmed.dropFirst(6)))
        }
        if trimmed.hasPrefix("/ask ") {
            return .ask(String(trimmed.dropFirst(5)))
        }
        return .unknown
    }
}
