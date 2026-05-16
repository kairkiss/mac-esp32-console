import Foundation

enum CompanionEventKind: String, Codable {
    case manualAction
    case telegramCommand
    case shortcutCommand
    case macContextChanged
    case deviceAction
    case otaStarted
    case otaProgress
    case otaSucceeded
    case otaFailed
    case networkChanged
    case quietSuppressed
    case automationDecision
    case automationSuppressed
}

struct CompanionEvent: Identifiable, Codable {
    var id = UUID()
    var date = Date()
    var source: CompanionEventSource
    var kind: CompanionEventKind
    var mode: CompanionMode?
    var title: String
    var detail: String
    var severity: CompanionSeverity
}
