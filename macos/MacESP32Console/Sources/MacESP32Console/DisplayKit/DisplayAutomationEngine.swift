import Foundation

struct DisplayAutomationDecision {
    var rule: DisplayAutomationRule
    var reason: String
}

struct DisplayAutomationEngine {
    var lastTriggered: [String: Date] = [:]
    var lastTrackKey = ""
    var remindedCalendarKey = ""

    mutating func evaluate(
        performance: MacPerformanceSnapshot,
        context: MacContextSnapshot,
        device: DeviceStatusSnapshot,
        enabledRules: Set<String>,
        now: Date = Date()
    ) -> DisplayAutomationDecision? {
        let decisions = candidateDecisions(performance: performance, context: context, device: device, enabledRules: enabledRules, now: now)
            .filter { canTrigger($0.rule, now: now) }
            .sorted { $0.rule.priority.rawValue > $1.rule.priority.rawValue }
        guard let decision = decisions.first else { return nil }
        lastTriggered[decision.rule.id] = now
        if decision.rule.id == "music", let playing = context.nowPlaying {
            lastTrackKey = "\(playing.sourceApp)|\(playing.title)|\(playing.artist)"
        }
        if decision.rule.id == "calendar", let event = context.nextEvent {
            remindedCalendarKey = "\(event.title)|\(event.time)"
        }
        return decision
    }

    mutating func resetCooldowns() {
        lastTriggered.removeAll()
        lastTrackKey = ""
        remindedCalendarKey = ""
    }

    private func candidateDecisions(
        performance: MacPerformanceSnapshot,
        context: MacContextSnapshot,
        device: DeviceStatusSnapshot,
        enabledRules: Set<String>,
        now: Date
    ) -> [DisplayAutomationDecision] {
        var output: [DisplayAutomationDecision] = []

        if enabledRules.contains("network"), device.online, device.networkReason != "ok", device.networkReason != "--" {
            output.append(.init(rule: .init(id: "network", title: "网络异常", scene: .networkError, priority: .alert, cooldown: 60), reason: device.networkReason))
        }

        if enabledRules.contains("calendar"), let event = context.nextEvent, let minutes = event.minutesLeft, minutes <= 15 {
            let key = "\(event.title)|\(event.time)"
            if key != remindedCalendarKey {
                output.append(.init(rule: .init(id: "calendar", title: "日程提醒", scene: .calendar, priority: .calendar, cooldown: 300), reason: "\(event.title) \(minutes) min"))
            }
        }

        if enabledRules.contains("music"), let playing = context.nowPlaying, playing.isPlaying {
            let key = "\(playing.sourceApp)|\(playing.title)|\(playing.artist)"
            if key != lastTrackKey {
                output.append(.init(rule: .init(id: "music", title: "音乐场景", scene: .music, priority: .codingMusic, cooldown: 30), reason: "\(playing.sourceApp): \(playing.title)"))
            }
        }

        if enabledRules.contains("coding"), isDeveloperApp(context.app) {
            let scene: DisplaySceneID = (performance.cpuPct > 70 || (performance.tempC ?? 0) > 70) ? .dashboard : .coding
            output.append(.init(rule: .init(id: "coding", title: "编程场景", scene: scene, priority: .codingMusic, cooldown: 60), reason: "\(context.app) cpu \(performance.cpuPct)%"))
        }

        if enabledRules.contains("night"), isLateNight(now), performance.idleS < 60, device.screenOn == "true" {
            output.append(.init(rule: .init(id: "night", title: "夜间场景", scene: .dreamcore, priority: .ambient, cooldown: 20 * 60), reason: "late night active"))
        }

        return output
    }

    private func canTrigger(_ rule: DisplayAutomationRule, now: Date) -> Bool {
        guard let last = lastTriggered[rule.id] else { return true }
        return now.timeIntervalSince(last) >= rule.cooldown
    }

    private func isDeveloperApp(_ app: String) -> Bool {
        let lower = app.lowercased()
        return ["terminal", "xcode", "visual studio code", "code", "cursor", "arduino", "codex", "claude"].contains { lower.contains($0) }
    }

    private func isLateNight(_ date: Date) -> Bool {
        Calendar.current.component(.hour, from: date) >= 23
    }
}
