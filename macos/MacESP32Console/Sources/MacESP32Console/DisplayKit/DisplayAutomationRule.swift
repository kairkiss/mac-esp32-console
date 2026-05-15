import Foundation

enum DisplayAutomationPriority: Int, Comparable {
    case ambient = 10
    case codingMusic = 30
    case calendar = 45
    case manual = 60
    case ota = 80
    case alert = 90

    static func < (lhs: DisplayAutomationPriority, rhs: DisplayAutomationPriority) -> Bool {
        lhs.rawValue < rhs.rawValue
    }
}

struct DisplayAutomationRule: Identifiable {
    var id: String
    var title: String
    var scene: DisplaySceneID
    var priority: DisplayAutomationPriority
    var cooldown: TimeInterval
}
