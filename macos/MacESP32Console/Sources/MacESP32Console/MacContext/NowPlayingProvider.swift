import AppKit
import Foundation

struct NowPlayingProvider {
    func snapshot() async -> NowPlayingSnapshot? {
        await snapshotWithHealth().snapshot
    }

    func snapshotWithHealth() async -> NowPlayingProviderResult {
        if let cached = await NowPlayingCache.shared.get(maxAge: 8) {
            return cached
        }
        let music = await query(appName: "Music", bundleID: "com.apple.Music")
        if let snapshot = music.snapshot {
            let result = NowPlayingProviderResult(snapshot: snapshot, appleMusicStatus: music.status, spotifyStatus: .notRunning, warning: music.warning)
            await NowPlayingCache.shared.set(result)
            return result
        }
        let spotify = await query(appName: "Spotify", bundleID: "com.spotify.client")
        let result = NowPlayingProviderResult(
            snapshot: spotify.snapshot,
            appleMusicStatus: music.status,
            spotifyStatus: spotify.status,
            warning: music.warning ?? spotify.warning
        )
        await NowPlayingCache.shared.set(result)
        return result
    }

    private func query(appName: String, bundleID: String) async -> (snapshot: NowPlayingSnapshot?, status: MacPermissionStatus, warning: String?) {
        let workspace = NSWorkspace.shared
        guard workspace.urlForApplication(withBundleIdentifier: bundleID) != nil else {
            return (nil, .notInstalled, "\(appName) 未安装，已跳过检测")
        }
        let running = workspace.runningApplications.contains { $0.bundleIdentifier == bundleID }
        guard running else {
            return (nil, .notRunning, "\(appName) 未运行，已跳过检测")
        }
        return await runScript(appName: appName, bundleID: bundleID)
    }

    private func runScript(appName: String, bundleID: String) async -> (snapshot: NowPlayingSnapshot?, status: MacPermissionStatus, warning: String?) {
        await Task.detached {
            let script = """
            tell application id "\(bundleID)"
              try
                set pState to player state as string
                if pState is "playing" then
                  set tName to name of current track
                  set tArtist to artist of current track
                  set tAlbum to album of current track
                  set pos to player position
                  set dur to duration of current track
                  return "playing|||SEP|||" & tName & "|||SEP|||" & tArtist & "|||SEP|||" & tAlbum & "|||SEP|||" & (pos as string) & "|||SEP|||" & (dur as string)
                else
                  return pState
                end if
              on error errMsg number errNo
                return "ERROR|||SEP|||" & errMsg & "|||SEP|||" & (errNo as string)
              end try
            end tell
            return ""
            """
            var error: NSDictionary?
            let value = NSAppleScript(source: script)?.executeAndReturnError(&error).stringValue ?? ""
            if let error {
                let warning = "\(appName) AppleScript error: \(error)"
                let status: MacPermissionStatus = String(describing: error).lowercased().contains("not authorized") ? .permissionDenied : .error
                return (nil, status, warning)
            }
            let parts = value.components(separatedBy: "|||SEP|||")
            if parts.first == "ERROR" {
                let warning = parts.dropFirst().joined(separator: " ")
                let status: MacPermissionStatus = warning.lowercased().contains("not authorized") ? .permissionDenied : .error
                return (nil, status, "\(appName)：\(warning)")
            }
            if parts.first == "paused" || parts.first == "stopped" {
                return (nil, .paused, nil)
            }
            guard parts.count >= 6, parts[0] == "playing", !parts[1].isEmpty else {
                return (nil, .notRunning, nil)
            }
            let position = Double(parts[4]) ?? 0
            let duration = Double(parts[5]) ?? 0
            let progress = duration > 0 ? max(0, min(1, position / duration)) : nil
            return (
                NowPlayingSnapshot(title: parts[1], artist: parts[2], album: parts[3].isEmpty ? nil : parts[3], isPlaying: true, sourceApp: appName, duration: duration > 0 ? duration : nil, position: position > 0 ? position : nil, progress: progress),
                .playing,
                nil
            )
        }.value
    }
}

private actor NowPlayingCache {
    static let shared = NowPlayingCache()
    private var result: NowPlayingProviderResult?
    private var date = Date.distantPast

    func get(maxAge: TimeInterval) -> NowPlayingProviderResult? {
        guard Date().timeIntervalSince(date) < maxAge else { return nil }
        return result
    }

    func set(_ value: NowPlayingProviderResult) {
        result = value
        date = Date()
    }
}
