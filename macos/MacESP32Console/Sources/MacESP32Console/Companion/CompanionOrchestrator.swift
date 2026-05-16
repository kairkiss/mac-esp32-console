import Foundation

struct CompanionPolicy {
    var autoEnabled: Bool
    var quietHoursEnabled = true
    var quietStartHour = 23
    var quietEndHour = 7
    var pausedUntil: Date?
    var enabledRules: Set<String>
}

struct CompanionState: Codable {
    var mode: CompanionMode = .normal
    var expression: ExpressionState = .normal
    var lastDecisionTitle = "待机"
    var lastDecisionReason = "normal"
    var lastError = ""
}

struct CompanionOrchestrator {
    private var lastDecisionAt: [String: Date] = [:]
    private var lastTrackKey = ""
    private var lastCalendarKey = ""

    mutating func decide(
        performance: MacPerformanceSnapshot,
        context: MacContextSnapshot,
        device: DeviceStatusSnapshot,
        isOTAWorking: Bool,
        policy: CompanionPolicy,
        now: Date = Date(),
        force: Bool = false
    ) -> CompanionDecision {
        guard policy.autoEnabled || force else {
            return .doNothing(reason: "自动场景关闭")
        }
        if let paused = policy.pausedUntil, paused > now, !force {
            return .doNothing(reason: "自动场景暂停到 \(paused.formatted(date: .omitted, time: .shortened))")
        }
        if isOTAWorking {
            return sceneDecision(.ota, reason: "OTA 正在进行", now: now, force: force)
        }
        if device.online, device.networkReason != "ok", device.networkReason != "--" {
            return sceneDecision(.networkError, reason: CompanionCopy.network(device.networkReason), now: now, force: force)
        }
        if performance.idleS > 20 * 60 || device.macLink == "locked" {
            return sceneDecision(.sleep, reason: "Mac 锁屏或长时间未操作", now: now, force: force)
        }
        if policy.enabledRules.contains("calendar"), let event = context.nextEvent, let minutes = event.minutesLeft, minutes <= 15 {
            let key = "\(event.title)|\(event.time)"
            if force || key != lastCalendarKey {
                lastCalendarKey = key
                let meeting = isMeeting(event.title)
                return sceneDecision(meeting ? .meeting : .calendar, reason: "\(event.title) \(minutes) 分钟后", now: now, force: force)
            }
        }
        if policy.enabledRules.contains("coding"), isDeveloperApp(context.app) {
            return sceneDecision(.coding, reason: "前台 App 是 \(context.app)", now: now, force: force)
        }
        if policy.enabledRules.contains("music"), let playing = context.nowPlaying, playing.isPlaying {
            let key = "\(playing.sourceApp)|\(playing.title)|\(playing.artist)"
            if force || key != lastTrackKey {
                lastTrackKey = key
                return sceneDecision(.music, reason: "\(playing.sourceApp)：\(playing.title)", now: now, force: force)
            }
        }
        if policy.enabledRules.contains("night"), isLateNight(now), performance.idleS < 60, device.screenOn == "true" {
            return sceneDecision(.night, reason: "深夜仍在使用 Mac", now: now, force: force)
        }
        return .doNothing(reason: "没有需要打断屏幕的事件")
    }

    mutating func resetCooldowns() {
        lastDecisionAt.removeAll()
        lastTrackKey = ""
        lastCalendarKey = ""
    }

    private mutating func sceneDecision(_ mode: CompanionMode, reason: String, now: Date, force: Bool) -> CompanionDecision {
        let key = "\(mode.rawValue)|\(reason)"
        if !force, let last = lastDecisionAt[key], now.timeIntervalSince(last) < mode.cooldown {
            return .doNothing(reason: "\(mode.title) 冷却中：\(reason)")
        }
        lastDecisionAt[key] = now
        let preset = ScenePresetLibrary.preset(for: mode.defaultScene)
        return .showScene(preset, reason: reason, mode: mode)
    }

    private func isDeveloperApp(_ app: String) -> Bool {
        let lower = app.lowercased()
        return ["terminal", "xcode", "visual studio code", "code", "cursor", "arduino", "codex", "claude"].contains { lower.contains($0) }
    }

    private func isMeeting(_ title: String) -> Bool {
        let lower = title.lowercased()
        return ["meeting", "zoom", "会议", "课", "class"].contains { lower.contains($0) }
    }

    private func isLateNight(_ date: Date) -> Bool {
        let hour = Calendar.current.component(.hour, from: date)
        return hour >= 23 || hour < 7
    }
}
