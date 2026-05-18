import Foundation

struct MacContextSnapshot {
    var app: String = "Unknown"
    var windowTitle: String = ""
    var permissionWarning: String?
    var source: String = "NSWorkspace"
    var nowPlaying: NowPlayingSnapshot?
    var nextEvent: CalendarEventSnapshot?
    var ecosystemHealth = MacEcosystemHealth()
    var updatedAt = Date()
}

struct NowPlayingSnapshot {
    var title: String
    var artist: String
    var album: String?
    var isPlaying: Bool = true
    var sourceApp: String
    var duration: Double?
    var position: Double?
    var progress: Double?
}

struct CalendarEventSnapshot {
    var title: String
    var time: String
    var minutesLeft: Int?
    var calendarName: String?
    var permissionWarning: String?
}
