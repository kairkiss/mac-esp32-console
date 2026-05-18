import Foundation

struct MacContextProvider {
    func snapshot() async -> MacContextSnapshot {
        var snap = await WindowContextProvider().snapshot()
        let nowPlaying = await NowPlayingProvider().snapshotWithHealth()
        let calendar = await CalendarContextProvider().snapshotWithHealth()
        snap.nowPlaying = nowPlaying.snapshot
        snap.nextEvent = calendar.event
        let windowStatus: MacPermissionStatus = {
            guard let warning = snap.permissionWarning, !warning.isEmpty else { return .normal }
            let lower = warning.lowercased()
            if lower.contains("not authorized") || lower.contains("permission") || lower.contains("权限") {
                return .needsAccessibilityPermission
            }
            return .appleScriptDenied
        }()
        snap.ecosystemHealth = MacEcosystemHealth(
            windowTitle: windowStatus,
            appleMusic: nowPlaying.appleMusicStatus,
            spotify: nowPlaying.spotifyStatus,
            calendar: calendar.status,
            latestWarning: snap.permissionWarning ?? nowPlaying.warning ?? calendar.event?.permissionWarning ?? ""
        )
        snap.updatedAt = Date()
        return snap
    }
}
