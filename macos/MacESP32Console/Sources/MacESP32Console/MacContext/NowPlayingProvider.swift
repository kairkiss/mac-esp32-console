import Foundation

struct NowPlayingProvider {
    func snapshot() async -> NowPlayingSnapshot? {
        if let music = await appleMusic() { return music }
        if let spotify = await spotify() { return spotify }
        return nil
    }

    private func appleMusic() async -> NowPlayingSnapshot? {
        await runScript(appName: "Music")
    }

    private func spotify() async -> NowPlayingSnapshot? {
        await runScript(appName: "Spotify")
    }

    private func runScript(appName: String) async -> NowPlayingSnapshot? {
        await Task.detached {
            let script = """
            if application "\(appName)" is running then
              tell application "\(appName)"
                try
                  if player state is playing then
                    set tName to name of current track
                    set tArtist to artist of current track
                    set tAlbum to album of current track
                    set pos to player position
                    set dur to duration of current track
                    return tName & "|||SEP|||" & tArtist & "|||SEP|||" & tAlbum & "|||SEP|||" & (pos as string) & "|||SEP|||" & (dur as string)
                  end if
                end try
              end tell
            end if
            return ""
            """
            var error: NSDictionary?
            let value = NSAppleScript(source: script)?.executeAndReturnError(&error).stringValue ?? ""
            let parts = value.components(separatedBy: "|||SEP|||")
            guard parts.count >= 5, !parts[0].isEmpty else { return nil }
            let position = Double(parts[3]) ?? 0
            let duration = Double(parts[4]) ?? 0
            let progress = duration > 0 ? max(0, min(1, position / duration)) : nil
            return NowPlayingSnapshot(title: parts[0], artist: parts[1], album: parts[2].isEmpty ? nil : parts[2], isPlaying: true, sourceApp: appName, duration: duration > 0 ? duration : nil, position: position > 0 ? position : nil, progress: progress)
        }.value
    }
}
