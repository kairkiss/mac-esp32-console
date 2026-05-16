import Foundation

enum CompanionMode: String, CaseIterable, Identifiable, Codable {
    case normal
    case focus
    case coding
    case music
    case calendar
    case meeting
    case night
    case sleep
    case diagnostics
    case ota
    case networkError
    case thermalAlert

    var id: String { rawValue }

    var title: String {
        switch self {
        case .normal: return "日常"
        case .focus: return "专注"
        case .coding: return "编程"
        case .music: return "音乐"
        case .calendar: return "日程"
        case .meeting: return "会议"
        case .night: return "夜间"
        case .sleep: return "睡眠"
        case .diagnostics: return "诊断"
        case .ota: return "更新"
        case .networkError: return "网络异常"
        case .thermalAlert: return "温度提醒"
        }
    }

    var subtitle: String {
        switch self {
        case .normal: return "安静陪伴，必要时显示状态。"
        case .focus: return "降低打扰，保留关键提醒。"
        case .coding: return "关注 App、窗口、CPU 和温度。"
        case .music: return "显示正在播放，不重复刷屏。"
        case .calendar: return "轻提醒下一项日程。"
        case .meeting: return "进入低打扰状态。"
        case .night: return "减少自动唤醒，屏幕轻一点。"
        case .sleep: return "Mac 锁屏或长时间 idle。"
        case .diagnostics: return "显示设备和链路检查。"
        case .ota: return "固件更新优先，禁止普通场景打断。"
        case .networkError: return "说清楚 Wi-Fi、MQTT 或 Mac 心跳问题。"
        case .thermalAlert: return "温度偏高时优先提示，但不制造恐慌。"
        }
    }

    var mood: String {
        switch self {
        case .normal: return "happy"
        case .focus, .coding, .calendar: return "focus"
        case .music: return "happy"
        case .meeting: return "quiet"
        case .night: return "sleepy"
        case .sleep: return "sleep"
        case .diagnostics, .ota: return "thinking"
        case .networkError: return "confused"
        case .thermalAlert: return "hot"
        }
    }

    var defaultScene: DisplaySceneID {
        switch self {
        case .normal: return .dashboard
        case .focus, .coding: return .coding
        case .music: return .music
        case .calendar, .meeting: return .calendar
        case .night: return .dreamcore
        case .sleep: return .night
        case .diagnostics: return .diagnostics
        case .ota: return .ota
        case .networkError: return .networkError
        case .thermalAlert: return .diagnostics
        }
    }

    var priority: Int {
        switch self {
        case .thermalAlert: return 100
        case .networkError: return 90
        case .ota: return 85
        case .diagnostics: return 70
        case .meeting: return 60
        case .calendar: return 55
        case .coding, .focus: return 45
        case .music: return 35
        case .night, .sleep: return 25
        case .normal: return 10
        }
    }

    var cooldown: TimeInterval {
        switch self {
        case .thermalAlert: return 300
        case .networkError: return 60
        case .ota: return 15
        case .calendar, .meeting: return 300
        case .coding, .focus: return 60
        case .music: return 30
        case .night: return 20 * 60
        case .sleep: return 10 * 60
        case .diagnostics: return 60
        case .normal: return 90
        }
    }

    var allowToasts: Bool { self != .ota && self != .networkError && self != .thermalAlert }
    var allowAutoWake: Bool { self != .night && self != .sleep }
}
