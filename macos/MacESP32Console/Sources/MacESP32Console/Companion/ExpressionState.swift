import Foundation

struct ExpressionState: Codable, Equatable {
    var mood: String
    var energy: Int
    var attention: Int
    var stress: Int
    var social: String
    var accessory: String
    var motion: String
    var reason: String
    var ttlMs: Int
    var source: String
    var priority: Int

    static let normal = ExpressionState(
        mood: "happy",
        energy: 55,
        attention: 50,
        stress: 10,
        social: "user_active",
        accessory: "none",
        motion: "breathe",
        reason: "normal",
        ttlMs: 120_000,
        source: "app",
        priority: CompanionMode.normal.priority
    )

    static func from(mode: CompanionMode, performance: MacPerformanceSnapshot, device: DeviceStatusSnapshot, reason: String) -> ExpressionState {
        var state: ExpressionState
        switch mode {
        case .coding, .focus:
            state = .init(mood: "focus", energy: 70, attention: 88, stress: 25, social: "user_active", accessory: "code", motion: "breathe", reason: reason, ttlMs: 180_000, source: "automation", priority: mode.priority)
        case .music:
            state = .init(mood: "happy", energy: 72, attention: 52, stress: 8, social: "user_active", accessory: "music", motion: "bounce", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .calendar:
            state = .init(mood: "focus", energy: 54, attention: 76, stress: 14, social: "user_active", accessory: "calendar", motion: "slow_blink", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .meeting:
            state = .init(mood: "quiet", energy: 38, attention: 72, stress: 20, social: "user_active", accessory: "calendar", motion: "slow_blink", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .night:
            state = .init(mood: "sleepy", energy: 24, attention: 35, stress: 8, social: "alone", accessory: "moon", motion: "slow_blink", reason: reason, ttlMs: 20 * 60_000, source: "automation", priority: mode.priority)
        case .sleep:
            state = .init(mood: "sleep", energy: 10, attention: 8, stress: 0, social: "alone", accessory: "none", motion: "sleep", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .diagnostics:
            state = .init(mood: "thinking", energy: 50, attention: 82, stress: 25, social: "user_active", accessory: "wifi", motion: "alert", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .ota:
            state = .init(mood: "thinking", energy: 45, attention: 92, stress: 35, social: "user_active", accessory: "ota", motion: "progress", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .networkError:
            state = .init(mood: "confused", energy: 48, attention: 90, stress: 65, social: "user_active", accessory: "wifi", motion: "alert", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .thermalAlert:
            state = .init(mood: "hot", energy: 62, attention: 95, stress: 82, social: "user_active", accessory: "heat", motion: "alert", reason: reason, ttlMs: 120_000, source: "automation", priority: mode.priority)
        case .normal:
            state = .normal
            state.reason = reason
        }
        if (performance.tempC ?? 0) >= 75 {
            state.mood = "hot"
            state.stress = max(state.stress, 75)
            state.accessory = "heat"
            state.motion = "alert"
            state.priority = max(state.priority, CompanionMode.thermalAlert.priority)
        } else if performance.cpuPct >= 80 || performance.memPct >= 85 {
            state.stress = max(state.stress, 58)
            state.energy = max(state.energy, 78)
        }
        if device.networkReason != "ok", device.networkReason != "--" {
            state.mood = "confused"
            state.stress = max(state.stress, 70)
            state.accessory = "wifi"
            state.priority = max(state.priority, CompanionMode.networkError.priority)
        }
        return state
    }
}
