import Foundation

enum MacPermissionStatus: String, Codable {
    case normal
    case needsAccessibilityPermission
    case appleScriptDenied
    case unavailable
    case notInstalled
    case notRunning
    case playing
    case paused
    case permissionDenied
    case error
    case authorized
    case notDetermined
    case denied
    case restricted

    var label: String {
        switch self {
        case .normal: return "正常"
        case .needsAccessibilityPermission: return "需要辅助功能权限"
        case .appleScriptDenied: return "AppleScript 被拒绝"
        case .unavailable: return "不可用"
        case .notInstalled: return "未安装"
        case .notRunning: return "未运行"
        case .playing: return "播放中"
        case .paused: return "暂停"
        case .permissionDenied: return "权限被拒绝"
        case .error: return "错误"
        case .authorized: return "已授权"
        case .notDetermined: return "未授权"
        case .denied: return "已拒绝"
        case .restricted: return "受限制"
        }
    }
}

struct MacEcosystemHealth: Codable, Equatable {
    var windowTitle: MacPermissionStatus = .normal
    var appleMusic: MacPermissionStatus = .notRunning
    var spotify: MacPermissionStatus = .notInstalled
    var calendar: MacPermissionStatus = .unavailable
    var latestWarning: String = ""

    var summary: String {
        let warning = latestWarning.isEmpty ? "" : " · \(latestWarning)"
        return "窗口 \(windowTitle.label) · Music \(appleMusic.label) · Spotify \(spotify.label) · 日历 \(calendar.label)\(warning)"
    }

    var isHealthy: Bool {
        [windowTitle, appleMusic, spotify, calendar].allSatisfy {
            switch $0 {
            case .normal, .notRunning, .notInstalled, .playing, .paused, .authorized:
                return true
            default:
                return false
            }
        }
    }

    var dictionary: [String: Any] {
        [
            "window_title": windowTitle.rawValue,
            "apple_music": appleMusic.rawValue,
            "spotify": spotify.rawValue,
            "calendar": calendar.rawValue,
            "latest_warning": latestWarning,
            "summary": summary
        ]
    }
}

struct NowPlayingProviderResult {
    var snapshot: NowPlayingSnapshot?
    var appleMusicStatus: MacPermissionStatus
    var spotifyStatus: MacPermissionStatus
    var warning: String?
}

struct CalendarContextResult {
    var event: CalendarEventSnapshot?
    var status: MacPermissionStatus
}
