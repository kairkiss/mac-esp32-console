import Foundation

struct CompanionPolicy {
    var autoEnabled: Bool
    var quietHoursEnabled = true
    var quietStartHour = 23
    var quietStartMinute = 30
    var quietEndHour = 8
    var quietEndMinute = 0
    var quietAllowsCriticalAlerts = true
    var quietAllowsManualActions = true
    var quietAllowsOTA = true
    var minimumAutoSceneIntervalSec: TimeInterval = 60
    var manualOverrideGraceSec: TimeInterval = 30
    var sameSceneCooldownSec: TimeInterval = 90
    var sameSongCooldownSec: TimeInterval = 300
    var sameWindowCooldownSec: TimeInterval = 180
    var nightAmbientCooldownSec: TimeInterval = 1200
    var networkErrorCooldownSec: TimeInterval = 120
    var thermalAlertCooldownSec: TimeInterval = 300
    var lastManualActionAt: Date?
    var pausedUntil: Date?
    var enabledRules: Set<String>
}

struct CompanionState: Codable {
    var mode: CompanionMode = .normal
    var expression: ExpressionState = .normal
    var lastDecisionTitle = "待机"
    var lastDecisionReason = "normal"
    var lastError = ""
    var lastExpressionApplied = "none"
    var lastExpressionSuppressed = "none"
    var lastExpressionTransition = "none"
    var lastExpressionPriority = 0
}

struct CompanionOrchestrator {
    private var lastDecisionAt: [String: Date] = [:]
    private var lastTrackKey = ""
    private var lastCalendarKey = ""
    private var lastAutoSceneAt = Date.distantPast
    private(set) var lastSuppressionEvents: [CompanionTimelineEvent] = []

    mutating func decide(
        performance: MacPerformanceSnapshot,
        context: MacContextSnapshot,
        device: DeviceStatusSnapshot,
        isOTAWorking: Bool,
        policy: CompanionPolicy,
        now: Date = Date(),
        force: Bool = false
    ) -> CompanionDecision {
        lastSuppressionEvents = []
        guard policy.autoEnabled || force else {
            return .doNothing(reason: "自动场景关闭")
        }
        if let paused = policy.pausedUntil, paused > now, !force {
            lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: nil, title: "自动场景被暂停", detail: "暂停到 \(paused.formatted(date: .omitted, time: .shortened))", severity: .warning))
            return .doNothing(reason: "自动场景暂停到 \(paused.formatted(date: .omitted, time: .shortened))")
        }
        let candidates = candidateDecisions(performance: performance, context: context, device: device, isOTAWorking: isOTAWorking, policy: policy, now: now, force: force)
        let quiet = policy.quietHoursEnabled && isQuietHours(now, policy: policy)
        var available: [CandidateDecision] = []
        for candidate in candidates {
            if candidate.priority < 90, let lastManual = policy.lastManualActionAt, now.timeIntervalSince(lastManual) < policy.manualOverrideGraceSec, !force {
                lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: candidate.mode, title: "手动操作保护窗口", detail: "\(candidate.mode.title) 被手动操作保护窗口抑制", severity: .info))
                continue
            }
            if candidate.priority < 90, now.timeIntervalSince(lastAutoSceneAt) < policy.minimumAutoSceneIntervalSec, !force {
                lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: candidate.mode, title: "自动场景最小间隔", detail: "\(candidate.mode.title) 等待 \(Int(policy.minimumAutoSceneIntervalSec)) 秒间隔", severity: .info))
                continue
            }
            if quiet && candidate.quietSuppressible && !force {
                lastSuppressionEvents.append(.init(source: .automation, kind: .quietSuppressed, mode: candidate.mode, title: "夜间安静策略抑制", detail: "\(candidate.mode.title)：\(candidate.reason)", severity: .warning))
                continue
            }
            if !force, let last = lastDecisionAt[candidate.cooldownKey], now.timeIntervalSince(last) < candidate.cooldown {
                lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: candidate.mode, title: cooldownTitle(for: candidate), detail: "\(candidate.mode.title)：\(candidate.reason)", severity: .info))
                continue
            }
            available.append(candidate)
        }
        guard let winner = available.sorted(by: { $0.priority > $1.priority }).first else {
            return .doNothing(reason: "没有需要打断屏幕的事件")
        }
        for candidate in available where candidate.id != winner.id && candidate.priority < winner.priority {
            lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: candidate.mode, title: "低优先级场景被抑制", detail: "\(candidate.mode.title) 被 \(winner.mode.title) 抑制", severity: .info))
        }
        lastDecisionAt[winner.cooldownKey] = now
        if winner.priority < 90 {
            lastAutoSceneAt = now
        }
        if winner.mode == .music, let playing = context.nowPlaying {
            lastTrackKey = "\(playing.sourceApp)|\(playing.title)|\(playing.artist)"
        }
        if (winner.mode == .calendar || winner.mode == .meeting), let event = context.nextEvent {
            lastCalendarKey = "\(event.title)|\(event.time)"
        }
        return winner.decision
    }

    mutating func consumeSuppressionEvents() -> [CompanionTimelineEvent] {
        defer { lastSuppressionEvents = [] }
        return lastSuppressionEvents
    }

    private mutating func candidateDecisions(
        performance: MacPerformanceSnapshot,
        context: MacContextSnapshot,
        device: DeviceStatusSnapshot,
        isOTAWorking: Bool,
        policy: CompanionPolicy,
        now: Date,
        force: Bool
    ) -> [CandidateDecision] {
        var output: [CandidateDecision] = []
        if let temp = performance.tempC, temp >= 75 {
            output.append(.widget(.thermalAlert(temp: temp), mode: .thermalAlert, priority: 100, reason: "CPU \(temp)C / 请检查散热", cooldown: policy.thermalAlertCooldownSec, quietSuppressible: false))
        }
        if isOTAWorking {
            output.append(.scene(.ota, priority: 95, reason: "OTA 正在进行", cooldown: 15, quietSuppressible: false))
        }
        if device.online, device.networkReason != "ok", device.networkReason != "--" {
            output.append(.scene(.networkError, priority: 90, reason: CompanionCopy.network(device.networkReason), cooldown: policy.networkErrorCooldownSec, quietSuppressible: false))
        }
        if device.macLocked || performance.idleS > 20 * 60 {
            output.append(.scene(.sleep, priority: 45, reason: device.macLocked ? "Mac 已锁屏" : "Mac 长时间未操作", cooldown: 600, quietSuppressible: false))
        }
        if policy.enabledRules.contains("calendar"), let event = context.nextEvent, let minutes = event.minutesLeft, minutes <= 15 {
            let key = "\(event.title)|\(event.time)"
            if force || key != lastCalendarKey {
                let meeting = isMeeting(event.title)
                output.append(.scene(meeting ? .meeting : .calendar, priority: 65, reason: "\(event.title) \(minutes) 分钟后", cooldown: 300, quietSuppressible: false))
            }
        }
        if policy.enabledRules.contains("coding"), isDeveloperApp(context.app) {
            let title = context.windowTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            let reason = title.isEmpty ? "前台 App 是 \(context.app)" : "前台 App 是 \(context.app) / \(title)"
            output.append(.widget(.focusTimer, mode: .coding, priority: 55, reason: reason, cooldown: policy.sameWindowCooldownSec, quietSuppressible: true))
        }
        if policy.enabledRules.contains("music") {
            if let playing = context.nowPlaying, playing.isPlaying {
                let key = "\(playing.sourceApp)|\(playing.title)|\(playing.artist)"
                if force || key != lastTrackKey {
                    output.append(.scene(.music, priority: 50, reason: "\(playing.sourceApp)：\(playing.title)", cooldown: policy.sameSongCooldownSec, quietSuppressible: true))
                } else {
                    lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: .music, title: "Music expression suppressed", detail: "same song cooldown：\(playing.title)", severity: .info))
                }
            } else if let detail = musicSkipReason(context) {
                lastSuppressionEvents.append(.init(source: .automation, kind: .automationSuppressed, mode: .music, title: "Music expression skipped", detail: detail, severity: .info))
            }
        }
        if policy.enabledRules.contains("night"), isQuietHours(now, policy: policy), performance.idleS < 60, device.screenOn == "true" {
            output.append(.scene(.night, priority: 40, reason: "深夜仍在使用 Mac", cooldown: policy.nightAmbientCooldownSec, quietSuppressible: false))
        }
        return output
    }

    mutating func resetCooldowns() {
        lastDecisionAt.removeAll()
        lastTrackKey = ""
        lastCalendarKey = ""
    }

    private func isDeveloperApp(_ app: String) -> Bool {
        let lower = app.lowercased()
        return ["terminal", "xcode", "visual studio code", "code", "cursor", "arduino", "codex", "claude"].contains { lower.contains($0) }
    }

    private func isMusicApp(_ app: String) -> Bool {
        let lower = app.lowercased()
        return lower.contains("music") || lower.contains("spotify")
    }

    private func musicSkipReason(_ context: MacContextSnapshot) -> String? {
        if isMusicApp(context.app) {
            return "\(context.app) is open but no active playback was detected."
        }
        if context.ecosystemHealth.appleMusic == .paused {
            return "Apple Music is open but no active playback was detected."
        }
        if context.ecosystemHealth.spotify == .paused {
            return "Spotify is open but no active playback was detected."
        }
        if context.ecosystemHealth.appleMusic == .permissionDenied || context.ecosystemHealth.spotify == .permissionDenied {
            return "Music provider AppleScript permission denied."
        }
        if context.ecosystemHealth.appleMusic == .error || context.ecosystemHealth.spotify == .error {
            return "Music provider was unreadable."
        }
        return nil
    }

    private func isMeeting(_ title: String) -> Bool {
        let lower = title.lowercased()
        return ["meeting", "zoom", "会议", "课", "class"].contains { lower.contains($0) }
    }

    private func isQuietHours(_ date: Date, policy: CompanionPolicy) -> Bool {
        let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
        let minuteOfDay = (comps.hour ?? 0) * 60 + (comps.minute ?? 0)
        let start = policy.quietStartHour * 60 + policy.quietStartMinute
        let end = policy.quietEndHour * 60 + policy.quietEndMinute
        if start <= end {
            return minuteOfDay >= start && minuteOfDay < end
        }
        return minuteOfDay >= start || minuteOfDay < end
    }

    private func cooldownTitle(for candidate: CandidateDecision) -> String {
        switch candidate.mode {
        case .music: return "同一首歌冷却中"
        case .coding: return "同一窗口冷却中"
        case .night: return "夜间提示冷却中"
        case .networkError: return "网络错误冷却中"
        case .thermalAlert: return "温度提醒冷却中"
        default: return "同一场景冷却中"
        }
    }
}

private struct CandidateDecision: Identifiable {
    var id: String { cooldownKey }
    var decision: CompanionDecision
    var mode: CompanionMode
    var priority: Int
    var reason: String
    var cooldown: TimeInterval
    var cooldownKey: String
    var quietSuppressible: Bool

    static func scene(_ mode: CompanionMode, priority: Int, reason: String, cooldown: TimeInterval, quietSuppressible: Bool) -> CandidateDecision {
        CandidateDecision(
            decision: .showScene(ScenePresetLibrary.preset(for: mode.defaultScene), reason: reason, mode: mode),
            mode: mode,
            priority: priority,
            reason: reason,
            cooldown: cooldown,
            cooldownKey: "\(mode.rawValue)|\(reason)",
            quietSuppressible: quietSuppressible
        )
    }

    static func widget(_ widget: CompanionWidget, mode: CompanionMode, priority: Int, reason: String, cooldown: TimeInterval, quietSuppressible: Bool) -> CandidateDecision {
        CandidateDecision(
            decision: .showWidget(widget, reason: reason, mode: mode),
            mode: mode,
            priority: priority,
            reason: reason,
            cooldown: cooldown,
            cooldownKey: "\(mode.rawValue)|\(reason)",
            quietSuppressible: quietSuppressible
        )
    }
}
