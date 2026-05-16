import Foundation

enum CompanionDecision {
    case showScene(DisplayScenePreset, reason: String, mode: CompanionMode)
    case showWidget(CompanionWidget, reason: String, mode: CompanionMode)
    case setMood(String, reason: String, mode: CompanionMode)
    case wakeScreen(reason: String, mode: CompanionMode)
    case screenOff(reason: String, mode: CompanionMode)
    case notifyApp(String)
    case notifyTelegram(String)
    case doNothing(reason: String)

    var reason: String {
        switch self {
        case .showScene(_, let reason, _), .showWidget(_, let reason, _), .setMood(_, let reason, _), .wakeScreen(let reason, _), .screenOff(let reason, _), .doNothing(let reason):
            return reason
        case .notifyApp(let message), .notifyTelegram(let message):
            return message
        }
    }

    var mode: CompanionMode? {
        switch self {
        case .showScene(_, _, let mode), .showWidget(_, _, let mode), .setMood(_, _, let mode), .wakeScreen(_, let mode), .screenOff(_, let mode):
            return mode
        case .notifyApp, .notifyTelegram, .doNothing:
            return nil
        }
    }
}

enum CompanionWidget {
    case thermalAlert(temp: Int)
    case focusTimer
    case systemAlert(title: String, detail: String)
}
