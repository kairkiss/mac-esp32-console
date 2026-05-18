import Foundation

enum CompanionEventSource: String, Codable, CaseIterable {
    case app
    case telegram
    case shortcuts
    case macContext
    case device
    case ota
    case network
    case automation
    case user
    case permission
}

enum CompanionSeverity: String, Codable {
    case info
    case success
    case warning
    case error
}

struct CompanionTimelineEvent: Identifiable, Codable {
    var id = UUID()
    var date = Date()
    var source: CompanionEventSource
    var kind: CompanionEventKind = .automationDecision
    var mode: CompanionMode?
    var title: String
    var detail: String
    var severity: CompanionSeverity
}
