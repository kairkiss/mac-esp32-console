import Foundation

enum ExpressionHealthEventType: String, Codable {
    case applied
    case skipped
    case suppressed
    case cleared
    case expired
    case replaced
}

struct ExpressionHealthEvent: Identifiable, Codable {
    var id = UUID()
    var timestamp = Date()
    var eventType: ExpressionHealthEventType
    var mode: String
    var mood: String
    var accessory: String
    var motion: String
    var personality: String
    var priority: Int
    var source: String
    var reason: String
    var ttlMs: Int
    var suppressedBy: String
    var skippedReason: String
    var clearReason: String

    init(
        eventType: ExpressionHealthEventType,
        mode: String,
        expression: ExpressionState,
        personality: String,
        source: String,
        reason: String,
        suppressedBy: String = "",
        skippedReason: String = "",
        clearReason: String = ""
    ) {
        self.eventType = eventType
        self.mode = mode
        self.mood = expression.mood
        self.accessory = expression.accessory
        self.motion = expression.motion
        self.personality = personality
        self.priority = expression.priority
        self.source = source
        self.reason = reason
        self.ttlMs = expression.ttlMs
        self.suppressedBy = suppressedBy
        self.skippedReason = skippedReason
        self.clearReason = clearReason
    }

    init(
        eventType: ExpressionHealthEventType,
        mode: CompanionMode?,
        mood: String,
        accessory: String,
        motion: String,
        personality: String,
        priority: Int,
        source: String,
        reason: String,
        ttlMs: Int = 0,
        suppressedBy: String = "",
        skippedReason: String = "",
        clearReason: String = ""
    ) {
        self.eventType = eventType
        self.mode = mode?.rawValue ?? "unknown"
        self.mood = mood
        self.accessory = accessory
        self.motion = motion
        self.personality = personality
        self.priority = priority
        self.source = source
        self.reason = reason
        self.ttlMs = ttlMs
        self.suppressedBy = suppressedBy
        self.skippedReason = skippedReason
        self.clearReason = clearReason
    }
}
