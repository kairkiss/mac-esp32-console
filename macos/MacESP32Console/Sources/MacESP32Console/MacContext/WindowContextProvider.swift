import AppKit
import Foundation

struct WindowContextProvider {
    func snapshot() async -> MacContextSnapshot {
        async let window = foregroundWindow()
        let app = NSWorkspace.shared.frontmostApplication?.localizedName ?? "Unknown"
        let result = await window
        return MacContextSnapshot(app: app, windowTitle: result.title, permissionWarning: result.warning, source: "NSWorkspace/System Events", nowPlaying: nil, nextEvent: nil, updatedAt: Date())
    }

    private func foregroundWindow() async -> (title: String, warning: String?) {
        await Task.detached {
            let script = """
            tell application "System Events"
              set frontApp to first application process whose frontmost is true
              try
                return name of front window of frontApp
              on error
                return ""
              end try
            end tell
            """
            var error: NSDictionary?
            let appleScript = NSAppleScript(source: script)
            let result = appleScript?.executeAndReturnError(&error).stringValue ?? ""
            if let error {
                return ("", "窗口标题权限受限：\(error)")
            }
            return (result, nil)
        }.value
    }
}
