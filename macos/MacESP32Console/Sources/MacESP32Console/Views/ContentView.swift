import SwiftUI

struct ContentView: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        NavigationSplitView {
            SidebarView(store: store)
                .navigationSplitViewColumnWidth(min: 260, ideal: 300, max: 360)
        } detail: {
            DetailShellView(store: store)
        }
        .background(VisualEffectView(material: .windowBackground, blendingMode: .behindWindow))
        .task {
            store.startPerformanceLoop()
        }
        .sheet(isPresented: $store.setupWizardPresented) {
            SetupWizardView(store: store)
                .frame(width: 760, height: 620)
        }
    }
}

struct SidebarView: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(spacing: 0) {
            List(selection: $store.selection) {
                Section {
                    ForEach(ConsoleSection.allCases) { item in
                        HStack(spacing: 10) {
                            Image(systemName: item.systemImage)
                                .foregroundStyle(.secondary)
                                .frame(width: 18)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(item.title)
                                Text(item.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                        }
                        .tag(item)
                    }
                } header: {
                    Text("桌面机器人")
                }
            }
            .listStyle(.sidebar)

            TelegramRemoteCard(store: store)
                .padding(14)
        }
    }
}

struct DetailShellView: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        ZStack {
            VisualEffectView(material: .underWindowBackground, blendingMode: .withinWindow)
                .ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 18) {
                    HeaderView(section: store.selection)

                    switch store.selection {
                    case .home:
                        CompanionHomePanel(store: store)
                    case .screen:
                        ScreenComposerPanel(store: store)
                    case .deepseek:
                        DeepSeekPanel(store: store)
                    case .performance:
                        PerformancePanel(store: store)
                    case .automation:
                        DisplayAutomationPanel(store: store)
                    case .device:
                        DevicePanel(store: store)
                    case .diagnostics:
                        DiagnosticsPanel(store: store)
                    }
                }
                .padding(24)
                .frame(maxWidth: 980, alignment: .topLeading)
            }
        }
    }
}

private struct CompanionHomePanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top, spacing: 18) {
                GlassPanel {
                    VStack(alignment: .leading, spacing: 16) {
                        HStack(alignment: .top) {
                            VStack(alignment: .leading, spacing: 6) {
                                Text("桌面机器人")
                                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                                Text(store.companionState.mode.subtitle)
                                    .font(.callout)
                                    .foregroundStyle(.secondary)
                                HStack {
                                    StatusPill(text: store.appVersion, isOn: true)
                                    StatusPill(text: store.displayAutomationEnabled ? "自动场景开启" : "自动场景关闭", isOn: store.displayAutomationEnabled)
                                    StatusPill(text: store.isTelegramRunning ? "Telegram 运行中" : "Telegram 未运行", isOn: store.isTelegramRunning)
                                }
                            }
                            Spacer()
                            Image(systemName: "robot")
                                .font(.system(size: 34, weight: .semibold))
                                .symbolRenderingMode(.hierarchical)
                                .foregroundStyle(.blue)
                                .frame(width: 58, height: 58)
                                .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 16))
                        }

                        HStack(spacing: 12) {
                            HomeStatusTile(title: "当前模式", value: store.companionState.mode.title, image: "switch.2")
                            HomeStatusTile(title: "心情", value: store.companionState.expression.mood, image: "face.smiling")
                            HomeStatusTile(title: "OLED", value: store.deviceStatus.scene, image: "display")
                            HomeStatusTile(title: "设备", value: store.deviceStatus.online ? "在线" : "离线", image: "dot.radiowaves.left.and.right")
                            HomeStatusTile(title: "锁屏", value: store.deviceStatus.lockState, image: "lock")
                            HomeStatusTile(title: "生态", value: store.macContext.ecosystemHealth.isHealthy ? "正常" : "需处理", image: "leaf")
                            HomeStatusTile(title: "OTA", value: store.otaStatus.securityLevel, image: "arrow.triangle.2.circlepath")
                        }

                        ExpressionMeterView(expression: store.companionState.expression)
                    }
                }

                VStack(spacing: 18) {
                    PreviewCanvasView(image: store.bitmap.previewImage)
                    GlassPanel {
                        VStack(alignment: .leading, spacing: 10) {
                            PanelTitle("当前状态", systemImage: "brain.head.profile")
                            Text(store.homeStatusMessage())
                                .font(.title3.weight(.semibold))
                            Text(store.nextStepSuggestion())
                                .font(.callout)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                            Text("最近决策：\(store.companionState.lastDecisionTitle) · \(store.companionState.lastDecisionReason)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                            let warning = store.latestWarningOrError()
                            if warning != "none" {
                                Text(warning)
                                    .font(.caption)
                                    .foregroundStyle(.orange)
                                    .lineLimit(2)
                            }
                        }
                    }
                }
                .frame(width: 330)
            }

            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    PanelTitle("快捷操作", systemImage: "bolt")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                        HomeActionButton(title: "唤醒 OLED", image: "sun.max") { Task { await store.wakeDevice() } }
                        HomeActionButton(title: "熄屏", image: "moon") { Task { await store.screenOffDevice() } }
                        HomeActionButton(title: "进入专注", image: "scope") { Task { await store.setCompanionMode(.focus) } }
                        HomeActionButton(title: "夜间模式", image: "sparkle.magnifyingglass") { Task { await store.setCompanionMode(.night) } }
                        HomeActionButton(title: "显示 Mac 状态", image: "gauge.with.dots.needle.67percent") { Task { await store.showPerformanceOnOLED() } }
                        HomeActionButton(title: "恢复连接", image: "wrench.and.screwdriver") { Task { await store.repairConnection() } }
                        HomeActionButton(title: "暂停 30 分钟", image: "pause.circle") { store.pauseDisplayAutomation30Minutes() }
                        HomeActionButton(title: "恢复自动", image: "wand.and.stars") { store.setDisplayAutomation(true) }
                    }
                }
            }

            HStack(alignment: .top, spacing: 18) {
                GlassPanel {
                    VStack(alignment: .leading, spacing: 12) {
                        PanelTitle("Mac 生态", systemImage: "macbook.and.iphone")
                        LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                            DeviceFact(title: "当前 App", value: store.macContext.app)
                            DeviceFact(title: "窗口", value: store.macContext.windowTitle.isEmpty ? "--" : store.macContext.windowTitle)
                            DeviceFact(title: "音乐", value: store.macContext.nowPlaying.map { "\($0.title) - \($0.artist)" } ?? "--")
                            DeviceFact(title: "Music 行为", value: store.musicBehaviorExplanation())
                            DeviceFact(title: "日程", value: store.macContext.nextEvent.map { "\($0.title) \($0.time)" } ?? "--")
                            DeviceFact(title: "权限健康", value: store.macContext.ecosystemHealth.summary)
                        }
                    }
                }

                GlassPanel {
                    VStack(alignment: .leading, spacing: 12) {
                        PanelTitle("最近事件", systemImage: "timeline.selection")
                        CompanionTimelineList(events: Array(store.companionTimeline.prefix(5)))
                    }
                }
            }

            GlassPanel {
                VStack(alignment: .leading, spacing: 10) {
                    PanelTitle("日用行为摘要", systemImage: "chart.bar.xaxis")
                    Text(store.dailyBehaviorSummary())
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    Text(store.expressionDailyHealthText())
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    let health = store.dailyHealthSummaryDictionary()
                    let expressionHealth = store.expressionDailyHealthSummaryDictionary()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
                        DeviceFact(title: "自动场景", value: "\(health["automation_decisions"] ?? 0)")
                        DeviceFact(title: "抑制", value: "\(health["automation_suppressions"] ?? 0)")
                        DeviceFact(title: "错误", value: "\(health["errors"] ?? 0)")
                        DeviceFact(title: "OLED", value: "\(health["oled_displays"] ?? 0)")
                        DeviceFact(title: "Telegram", value: "\(health["telegram_commands"] ?? 0)")
                        DeviceFact(title: "Shortcuts", value: "\(health["shortcuts_actions"] ?? 0)")
                        DeviceFact(title: "网络变化", value: "\(health["network_changes"] ?? 0)")
                        DeviceFact(title: "权限提示", value: "\(health["permission_warnings"] ?? 0)")
                        DeviceFact(title: "表情应用", value: "\(expressionHealth["expression_applied"] ?? 0)")
                        DeviceFact(title: "表情跳过", value: "\(expressionHealth["expression_skipped"] ?? 0)")
                        DeviceFact(title: "表情清理", value: "\(expressionHealth["expression_cleared"] ?? 0)")
                        DeviceFact(title: "Critical", value: "\(expressionHealth["critical_expression"] ?? 0)")
                    }
                    Text("如果抑制次数明显高于自动场景次数，说明防刷屏策略正在工作；如果错误次数增加，优先看“诊断与向导”。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}

private struct HomeStatusTile: View {
    let title: String
    let value: String
    let image: String

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label(title, systemImage: image)
                .font(.caption)
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "--" : value)
                .font(.system(.title3, design: .rounded).weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 14))
    }
}

private struct ExpressionMeterView: View {
    let expression: ExpressionState

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            HStack {
                Label("Expression", systemImage: "waveform.path.ecg")
                    .font(.headline)
                Spacer()
                Text("\(expression.accessory) · \(expression.motion)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            meter("Energy", expression.energy, .blue)
            meter("Attention", expression.attention, .green)
            meter("Stress", expression.stress, .orange)
            Text(expression.reason)
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
    }

    private func meter(_ title: String, _ value: Int, _ color: Color) -> some View {
        HStack {
            Text(title)
                .font(.caption)
                .foregroundStyle(.secondary)
                .frame(width: 72, alignment: .leading)
            ProgressView(value: Double(value), total: 100)
                .tint(color)
            Text("\(value)")
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .frame(width: 34, alignment: .trailing)
        }
    }
}

private struct HomeActionButton: View {
    let title: String
    let image: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label(title, systemImage: image)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.bordered)
        .controlSize(.large)
    }
}

private struct CompanionTimelineList: View {
    let events: [CompanionTimelineEvent]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            if events.isEmpty {
                Text("暂无事件")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(events) { event in
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: icon(for: event.severity))
                            .foregroundStyle(color(for: event.severity))
                            .frame(width: 18)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(event.title)
                                    .font(.caption.weight(.semibold))
                                Spacer()
                                Text(event.date.formatted(date: .omitted, time: .shortened))
                                    .font(.caption2)
                                    .foregroundStyle(.tertiary)
                            }
                            Text(event.detail)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(2)
                        }
                    }
                }
            }
        }
    }

    private func icon(for severity: CompanionSeverity) -> String {
        switch severity {
        case .info: return "circle"
        case .success: return "checkmark.circle.fill"
        case .warning: return "exclamationmark.triangle.fill"
        case .error: return "xmark.octagon.fill"
        }
    }

    private func color(for severity: CompanionSeverity) -> Color {
        switch severity {
        case .info: return .secondary
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}

private struct DiagnosticsPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GlassPanel {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        PanelTitle("系统诊断", systemImage: "stethoscope")
                        Text("检查 Mosquitto、Node-RED、Hammerspoon、Mac 状态脚本、ESP32 在线状态和 Mac MQTT IP。")
                            .font(.callout)
                            .foregroundStyle(.secondary)
                        if diagnosticReady {
                            Text("上次检查：\(store.diagnosticReport.updatedAt.formatted(date: .omitted, time: .standard)) · \(store.diagnosticReport.summary)")
                                .font(.caption)
                                .foregroundStyle(store.diagnosticReport.hasFailure ? .red : .secondary)
                        }
                    }
                    Spacer()
                    Button {
                        Task { await store.runDiagnostics() }
                    } label: {
                        if store.isDiagnosticsRunning {
                            ProgressView().controlSize(.small)
                        }
                        Label("运行检查", systemImage: "play.circle")
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(store.isDiagnosticsRunning)
                }
            }

            if !store.diagnosticReport.macIPs.isEmpty {
                GlassPanel {
                    VStack(alignment: .leading, spacing: 12) {
                        PanelTitle("检测到的 Mac IP", systemImage: "network")
                        ForEach(store.diagnosticReport.macIPs, id: \.self) { ip in
                            HStack {
                                Text(ip)
                                    .font(.system(.body, design: .monospaced))
                                Spacer()
                                Button {
                                    store.applyDetectedMacIP(ip)
                                } label: {
                                    Label("设为 MQTT_HOST", systemImage: "checkmark.circle")
                                }
                                .buttonStyle(.bordered)
                            }
                        }
                    }
                }
            }

            LazyVStack(alignment: .leading, spacing: 12) {
                ForEach(store.diagnosticReport.items) { item in
                    DiagnosticRow(item: item)
                }
            }

            GlassPanel {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        PanelTitle("首次配置向导", systemImage: "wand.and.stars")
                        Text("重新打开分步设置：Node-RED、Wi-Fi/MQTT、DeepSeek、Telegram 和最终诊断。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        store.reopenSetupWizard()
                    } label: {
                        Label("打开向导", systemImage: "arrow.up.forward.app")
                    }
                    .buttonStyle(.bordered)
                }
            }

            GlassPanel {
                HStack(alignment: .center, spacing: 16) {
                    VStack(alignment: .leading, spacing: 4) {
                        PanelTitle("一键连接恢复", systemImage: "arrow.triangle.2.circlepath")
                        Text("自动检查 Mac IP、Node-RED、Mosquitto、ESP32 在线状态，并按当前配置刷新 MQTT/配网参数。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        Task { await store.repairConnection() }
                    } label: {
                        if store.isRepairingConnection {
                            ProgressView().controlSize(.small)
                        }
                        Label("修复连接", systemImage: "wrench.and.screwdriver")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isRepairingConnection)
                }
            }

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle("Companion Timeline", systemImage: "timeline.selection")
                    Picker("过滤", selection: $store.timelineFilter) {
                        ForEach(CompanionTimelineFilter.allCases) { filter in
                            Text(filter.label).tag(filter)
                        }
                    }
                    .pickerStyle(.segmented)
                    CompanionTimelineList(events: store.filteredTimeline())
                }
            }

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle("Mac 生态上下文", systemImage: "sparkles.rectangle.stack")
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 10)], spacing: 10) {
                        DeviceFact(title: "当前 App", value: store.macContext.app)
                        DeviceFact(title: "窗口标题", value: store.macContext.windowTitle.isEmpty ? "--" : store.macContext.windowTitle)
                        DeviceFact(title: "Now Playing", value: store.macContext.nowPlaying.map { "\($0.title) - \($0.artist)" } ?? "--")
                        DeviceFact(title: "Music 行为", value: store.musicBehaviorExplanation())
                        DeviceFact(title: "下一日程", value: store.macContext.nextEvent.map { "\($0.title) \($0.time)" } ?? "--")
                        DeviceFact(title: "权限状态", value: store.macContext.permissionWarning ?? store.macContext.nextEvent?.permissionWarning ?? "ok")
                        DeviceFact(title: "窗口标题", value: store.macContext.ecosystemHealth.windowTitle.label)
                        DeviceFact(title: "Apple Music", value: store.macContext.ecosystemHealth.appleMusic.label)
                        DeviceFact(title: "Spotify", value: store.macContext.ecosystemHealth.spotify.label)
                        DeviceFact(title: "Calendar", value: store.macContext.ecosystemHealth.calendar.label)
                        DeviceFact(title: "生态提示", value: store.macContext.ecosystemHealth.latestWarning.isEmpty ? "ok" : store.macContext.ecosystemHealth.latestWarning)
                    }
                    HStack {
                        Button("显示 App 卡片") {
                            Task { await store.showAppContextCard() }
                        }
                        .buttonStyle(.bordered)
                        Button("显示音乐") {
                            Task { await store.showMusicCard() }
                        }
                        .buttonStyle(.bordered)
                        Button("显示日程") {
                            Task { await store.showCalendarCard() }
                        }
                        .buttonStyle(.bordered)
                    }
                }
            }

            LogPanel(store: store, category: .diagnostics)
        }
        .task {
            if store.diagnosticReport.items.isEmpty {
                await store.runDiagnostics()
            }
        }
    }

    private var diagnosticReady: Bool {
        !store.diagnosticReport.items.isEmpty
    }
}

private struct DisplayAutomationPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    PanelTitle("自动场景调度器", systemImage: "wand.and.stars")
                    Toggle("启用自动场景", isOn: $store.displayAutomationEnabled)
                        .toggleStyle(.switch)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 12)], spacing: 10) {
                        Toggle("编程场景", isOn: $store.automationCodingEnabled)
                        Toggle("音乐场景", isOn: $store.automationMusicEnabled)
                        Toggle("日程提醒", isOn: $store.automationCalendarEnabled)
                        Toggle("夜间/梦核", isOn: $store.automationNightEnabled)
                        Toggle("网络异常提醒", isOn: $store.automationNetworkEnabled)
                    }
                    .toggleStyle(.checkbox)

                    HStack {
                        Button {
                            Task { await store.evaluateDisplayAutomationNow() }
                        } label: {
                            Label("立即评估一次", systemImage: "play.circle")
                        }
                        .buttonStyle(.borderedProminent)

                        Button {
                            store.pauseDisplayAutomation30Minutes()
                        } label: {
                            Label("暂停 30 分钟", systemImage: "pause.circle")
                        }
                        .buttonStyle(.bordered)
                    }
                    Text("优先级：alert > ota > manual > calendar > coding/music > ambient。自动场景不会在 OTA、DeepSeek 或手动发送时抢屏。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Quiet Hours：23:30 - 08:00。夜间会抑制普通 coding/music 刷屏，但允许 OTA、网络异常、过热和手动动作。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text(store.expressionDailyHealthText())
                        .font(.callout)
                        .foregroundStyle(.secondary)
                    let expressionHealth = store.expressionDailyHealthSummaryDictionary()
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 180), spacing: 10)], spacing: 10) {
                        DeviceFact(title: "Applied", value: store.companionState.lastExpressionApplied)
                        DeviceFact(title: "Suppressed", value: store.companionState.lastExpressionSuppressed)
                        DeviceFact(title: "Transition", value: store.companionState.lastExpressionTransition)
                        DeviceFact(title: "Priority", value: "\(store.companionState.lastExpressionPriority)")
                        DeviceFact(title: "Personality", value: store.deviceStatus.expressionPersonality)
                        DeviceFact(title: "TTL Left", value: store.deviceStatus.expressionTtlRemainingLabel)
                        DeviceFact(title: "1h Applied", value: "\(expressionHealth["expression_applied"] ?? 0)")
                        DeviceFact(title: "1h Skipped", value: "\(expressionHealth["expression_skipped"] ?? 0)")
                        DeviceFact(title: "1h Cleared", value: "\(expressionHealth["expression_cleared"] ?? 0)")
                        DeviceFact(title: "Music Explain", value: store.musicBehaviorExplanation())
                    }
                    Text(store.expressionHumanSummary())
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("最近跳过：\(expressionHealth["last_skipped_reason"] ?? "none")")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }

            GlassPanel {
                VStack(alignment: .leading, spacing: 12) {
                    PanelTitle("Display Event Timeline", systemImage: "timeline.selection")
                    ForEach(store.displayEvents) { event in
                        HStack {
                            Text(event.date.formatted(date: .omitted, time: .standard))
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .frame(width: 72, alignment: .leading)
                            Text(event.rule)
                                .font(.caption.weight(.semibold))
                                .frame(width: 92, alignment: .leading)
                            Text(event.scene.rawValue)
                                .font(.caption.monospaced())
                                .frame(width: 100, alignment: .leading)
                            Text(event.reason)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }
                    if store.displayEvents.isEmpty {
                        Text("暂无触发记录")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}

private struct DiagnosticRow: View {
    let item: DiagnosticItem

    var body: some View {
        GlassPanel {
            HStack(alignment: .top, spacing: 12) {
                StatusPill(text: item.status.label, isOn: item.status == .pass)
                    .padding(.top, 1)
                VStack(alignment: .leading, spacing: 5) {
                    Text(item.title)
                        .font(.headline)
                    Text(item.detail.isEmpty ? "--" : item.detail)
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                    if !item.fix.isEmpty {
                        Text(item.fix)
                            .font(.caption)
                            .foregroundStyle(item.status == .fail ? .red : .secondary)
                    }
                }
                Spacer()
            }
        }
    }
}

private struct SetupWizardView: View {
    @ObservedObject var store: ConsoleStore
    @State private var step = 0

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Mac-esp32 控制台设置")
                        .font(.system(size: 26, weight: .semibold, design: .rounded))
                    Text(stepTitle)
                        .foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    store.finishSetupWizard()
                } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .font(.title3)
                .foregroundStyle(.secondary)
            }
            .padding(24)

            Divider()

            TabView(selection: $step) {
                WizardNodeRedStep(store: store).tag(0)
                WizardNetworkStep(store: store).tag(1)
                WizardPermissionsStep(store: store).tag(2)
                WizardAIAndTelegramStep(store: store).tag(3)
                WizardOTAStep(store: store).tag(4)
                WizardFinishStep(store: store).tag(5)
            }
            .tabViewStyle(.automatic)
            .padding(24)

            Divider()

            HStack {
                Text("\(step + 1) / 6")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
                Button("上一步") { step = max(0, step - 1) }
                    .disabled(step == 0)
                Button(step == 5 ? "完成" : "下一步") {
                    if step == 5 {
                        store.finishSetupWizard()
                    } else {
                        step += 1
                    }
                }
                .buttonStyle(.borderedProminent)
            }
            .padding(20)
        }
        .background(VisualEffectView(material: .hudWindow, blendingMode: .behindWindow))
    }

    private var stepTitle: String {
        switch step {
        case 0: return "确认 Node-RED 和本机服务"
        case 1: return "配置 Wi-Fi、MQTT 和 ESP32"
        case 2: return "检查 Mac 生态权限"
        case 3: return "配置 DeepSeek 和 Telegram"
        case 4: return "确认 OTA 更新入口"
        default: return "运行诊断并完成"
        }
    }
}

private struct WizardNodeRedStep: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            PanelTitle("Node-RED", systemImage: "point.3.connected.trianglepath.dotted")
            TextField("Node-RED URL", text: $store.nodeRedURL)
                .textFieldStyle(.roundedBorder)
            Text("默认是 http://127.0.0.1:1880。App 通过它发送 OLED bitmap、设备控制命令，并读取 ESP32 状态。")
                .foregroundStyle(.secondary)
            Button {
                Task { await store.runDiagnostics() }
            } label: {
                Label("测试本机服务", systemImage: "checkmark.seal")
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
    }
}

private struct NetworkOnboardingPanel: View {
    @ObservedObject var store: ConsoleStore
    @ObservedObject private var ble: BLEProvisioningService
    @State private var revealPassword = false

    init(store: ConsoleStore) {
        self.store = store
        _ble = ObservedObject(wrappedValue: store.bleProvisioningService)
    }

    private var displayedNetworks: [NearbyWiFiNetwork] {
        ble.networks.isEmpty ? store.nearbyWiFiNetworks : ble.networks
    }

    private var isWorking: Bool {
        store.onboardingPhase.isWorking || store.isDeviceBusy || store.isRepairingConnection ||
            [.connecting, .discovering, .submitting].contains(ble.state)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                PanelTitle("更换 Wi-Fi / 恢复连接", systemImage: "wifi.router")
                Spacer()
                StatusPill(text: store.onboardingPhase.title, isOn: store.onboardingPhase == .completed || store.onboardingPhase == .deviceOnline || store.onboardingPhase == .portalReady)
            }

            HStack(alignment: .top, spacing: 10) {
                Image(systemName: store.onboardingPhase == .failed || store.onboardingPhase == .fallback ? "exclamationmark.triangle.fill" : "sparkles")
                    .foregroundStyle(store.onboardingPhase == .failed || store.onboardingPhase == .fallback ? Color.orange : Color.accentColor)
                Text(store.onboardingMessage)
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
                DeviceFact(title: "ESP32", value: store.deviceStatus.online ? "在线" : "等待恢复")
                DeviceFact(title: "BLE 配网", value: ble.state.title)
                DeviceFact(title: "设备阶段", value: ble.status?.phase ?? store.deviceStatus.networkV2Phase)
                DeviceFact(title: "Mac Broker", value: ble.status?.brokerMethod ?? store.deviceStatus.brokerDiscoveryMethod)
            }

            GroupBox {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Label("蓝牙安全配网", systemImage: "antenna.radiowaves.left.and.right")
                            .font(.headline)
                        Spacer()
                        StatusPill(text: ble.state.title, isOn: ble.state == .ready || ble.state == .verifying || ble.state == .completed)
                    }
                    Text("Mac 保持当前 Wi-Fi。ESP32 扫描并验证新网络；首次写入时，请输入 OLED 显示的六位配对码。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Mac 当前 Wi-Fi：\(store.currentMacSSID)")
                        .font(.caption)
                        .foregroundStyle(.secondary)

                    HStack(spacing: 10) {
                        Button {
                            Task { await store.startBLEOnboarding() }
                        } label: {
                            Label("查找设备", systemImage: "dot.radiowaves.left.and.right")
                        }
                        .buttonStyle(.borderedProminent)

                        if ble.state == .ready || ble.state == .verifying || ble.state == .completed {
                            Button {
                                Task { await store.scanWiFiOverBLE() }
                            } label: {
                                Label("扫描附近 Wi-Fi", systemImage: "wifi")
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if !ble.devices.isEmpty, ble.state == .scanning || ble.state == .connecting {
                        ForEach(ble.devices) { device in
                            Button {
                                store.connectBLEDevice(device.id)
                            } label: {
                                HStack {
                                    Image(systemName: "cpu")
                                    Text(device.name)
                                    Spacer()
                                    Text("\(device.rssi) dBm")
                                        .foregroundStyle(.secondary)
                                }
                            }
                            .buttonStyle(.bordered)
                        }
                    }

                    if let status = ble.status {
                        Text(status.progressLabel)
                            .font(.callout)
                        Text("SSID \(status.currentSSID.isEmpty ? "--" : status.currentSSID) · IP \(status.wifiIP.isEmpty ? "--" : status.wifiIP) · MQTT \(status.mqttConnected ? "已连接" : "等待") · MacLink \(status.macLink)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    if !ble.profiles.isEmpty {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("已保存网络（密码不会显示）")
                                .font(.caption.bold())
                            ForEach(ble.profiles) { profile in
                                HStack {
                                    Image(systemName: profile.active ? "checkmark.circle.fill" : "circle")
                                        .foregroundStyle(profile.active ? Color.green : Color.secondary)
                                    Text(profile.ssid)
                                    Spacer()
                                    Text("优先级 \(profile.priority)")
                                        .foregroundStyle(.secondary)
                                    Button {
                                        Task { await store.adjustBLEProfilePriority(profile, delta: 10) }
                                    } label: {
                                        Image(systemName: "arrow.up")
                                    }
                                    .buttonStyle(.plain)
                                    .help("提高优先级")
                                    Button {
                                        Task { await store.toggleBLEProfile(profile) }
                                    } label: {
                                        Image(systemName: profile.enabled ? "pause.circle" : "play.circle")
                                    }
                                    .buttonStyle(.plain)
                                    .help(profile.enabled ? "停用" : "启用")
                                    Button(role: .destructive) {
                                        Task { await store.deleteBLEProfile(profile) }
                                    } label: {
                                        Image(systemName: "trash")
                                    }
                                    .buttonStyle(.plain)
                                    .help("删除")
                                }
                                .font(.caption)
                            }
                        }
                    }
                }
                .padding(4)
            }

            HStack(spacing: 10) {
                TextField("新 Wi-Fi 名称", text: $store.wifiSSID)
                    .textFieldStyle(.roundedBorder)
                if !displayedNetworks.isEmpty {
                    Menu {
                        ForEach(displayedNetworks) { network in
                            Button(network.label) { store.selectBLENetwork(network) }
                        }
                    } label: {
                        Label("附近 Wi-Fi", systemImage: "wifi")
                    }
                    .menuStyle(.borderlessButton)
                }
            }

            HStack {
                if revealPassword {
                    TextField(store.openWiFiNetwork ? "开放网络无需密码" : "新 Wi-Fi 密码", text: $store.wifiPassword)
                        .textFieldStyle(.roundedBorder)
                } else {
                    SecureField(store.openWiFiNetwork ? "开放网络无需密码" : "新 Wi-Fi 密码", text: $store.wifiPassword)
                        .textFieldStyle(.roundedBorder)
                }
                Button {
                    revealPassword.toggle()
                } label: {
                    Image(systemName: revealPassword ? "eye.slash" : "eye")
                }
                .buttonStyle(.borderless)
                .help(revealPassword ? "隐藏密码" : "显示密码")
            }
            .disabled(store.openWiFiNetwork)
            Toggle("这是无密码开放网络", isOn: $store.openWiFiNetwork)
                .toggleStyle(.checkbox)

            Button {
                Task { await store.submitBLEProfile() }
            } label: {
                HStack {
                    if isWorking { ProgressView().controlSize(.small) }
                    Label("安全写入并验证", systemImage: "lock.shield")
                    Spacer()
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .disabled(isWorking || ![.ready, .verifying, .completed].contains(ble.state) || store.wifiSSID.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

            DisclosureGroup("高级与 Setup AP 恢复") {
                VStack(alignment: .leading, spacing: 10) {
                    Text("仅在 BLE 不可用或旧固件排障时使用。下面的热点流程可能让 Mac 暂时离开当前网络。")
                        .foregroundStyle(.orange)
                    Toggle("旧流程：允许 Mac 自动切换 Wi-Fi", isOn: $store.autoJoinTargetWiFi)
                        .toggleStyle(.checkbox)
                    HStack(spacing: 10) {
                        Button("检查旧连接路径") { Task { await store.prepareNetworkOnboarding() } }
                        Button("连接设备热点") { Task { await store.connectSetupAP() } }
                        Button("热点扫描") { Task { await store.scanNearbyWiFi() } }
                    }
                    .buttonStyle(.bordered)
                    TextField("Setup Portal URL", text: $store.configPortalURL)
                        .textFieldStyle(.roundedBorder)
                    HStack {
                        TextField("Mac MQTT IP", text: $store.macMqttHost)
                            .textFieldStyle(.roundedBorder)
                        TextField("Port", value: $store.mqttPort, format: .number)
                            .textFieldStyle(.roundedBorder)
                            .frame(width: 90)
                    }
                    HStack {
                        Button("在线写入") { Task { await store.applyNetworkConfigOnline() } }
                        Button("热点直写") { Task { await store.applyNetworkConfigDirect() } }
                        Button("打开配网页面") { store.openConfigPortal() }
                        Button("开启热点 10 分钟") { Task { await store.startConfigPortal() } }
                        Button("关闭热点") { Task { await store.stopConfigPortal() } }
                    }
                    .buttonStyle(.bordered)
                    .disabled(isWorking)
                    Text("高级入口用于兼容和排障。设备完全离线时，在线开启热点命令无法到达，请直接连接 MacESP32-Setup。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
                .padding(.top, 8)
            }
            .font(.caption)

            if let status = store.portalStatus {
                Text("设备状态：\(status.onboardingState) · Wi-Fi \(status.wifiConnectState) · MQTT \(status.mqttVerificationState) · \(status.configApplyResult)")
                    .font(.caption)
                    .foregroundStyle(status.configApplyResult == "failed" ? .orange : .secondary)
            }
        }
    }
}

private struct WizardNetworkStep: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            NetworkOnboardingPanel(store: store)
            Spacer()
        }
        .task { await store.prepareNetworkOnboarding() }
    }
}

private struct WizardPermissionsStep: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PanelTitle("Mac 生态权限", systemImage: "lock.shield")
            Text("权限失败不会阻止 OLED 基础显示，只会影响窗口标题、日程和音乐上下文。")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 10)], spacing: 10) {
                DeviceFact(title: "窗口标题", value: store.macContext.ecosystemHealth.windowTitle.label)
                DeviceFact(title: "Apple Music", value: store.macContext.ecosystemHealth.appleMusic.label)
                DeviceFact(title: "Spotify", value: store.macContext.ecosystemHealth.spotify.label)
                DeviceFact(title: "Calendar", value: store.macContext.ecosystemHealth.calendar.label)
            }
            Text(store.macContext.ecosystemHealth.latestWarning.isEmpty ? "当前没有权限警告。" : store.macContext.ecosystemHealth.latestWarning)
                .foregroundStyle(store.macContext.ecosystemHealth.isHealthy ? Color.secondary : Color.orange)
            Button {
                Task { await store.refreshMacContext() }
            } label: {
                Label("重新检查权限健康", systemImage: "arrow.clockwise")
            }
            .buttonStyle(.borderedProminent)
            Spacer()
        }
    }
}

private struct WizardAIAndTelegramStep: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PanelTitle("AI / Telegram", systemImage: "sparkles")
            SecureField("DeepSeek API Key", text: $store.deepSeekAPIKey)
                .textFieldStyle(.roundedBorder)
            TextField("DeepSeek Model", text: $store.deepSeekModel)
                .textFieldStyle(.roundedBorder)
            Divider()
            SecureField("Telegram Bot Token", text: $store.telegramToken)
                .textFieldStyle(.roundedBorder)
            TextField("允许的 chat_id，多个用逗号分隔", text: $store.telegramAllowedChatId)
                .textFieldStyle(.roundedBorder)
            Toggle("测试模式：允许所有 chat_id", isOn: $store.telegramAllowAllChatsForTesting)
                .toggleStyle(.checkbox)
            Toggle("启动 App 后自动监听 Telegram", isOn: $store.telegramAutoStart)
                .toggleStyle(.checkbox)
            Text("默认只允许白名单 chat_id 执行设备操作。测试模式只建议临时开启。API Key、Bot Token 和 Wi-Fi 密码保存到 macOS Keychain，不写入仓库。")
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

private struct WizardOTAStep: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            PanelTitle("OTA 更新", systemImage: "arrow.triangle.2.circlepath")
            Text("OTA 适合局域网内更新固件。不确定分区或空间时，优先用 USB。更新时不要断电。")
                .foregroundStyle(.secondary)
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 190), spacing: 10)], spacing: 10) {
                DeviceFact(title: "当前固件", value: store.deviceStatus.firmware)
                DeviceFact(title: "OTA 支持", value: store.otaStatus.otaSupported ? "可用" : store.otaStatus.reason)
                DeviceFact(title: "安全级别", value: store.otaStatus.securityLevel)
                DeviceFact(title: "上次结果", value: store.otaStatus.lastOTAResult)
            }
            HStack {
                Button {
                    Task { await store.queryOTAStatus() }
                } label: {
                    Label("查询 OTA 状态", systemImage: "magnifyingglass")
                }
                .buttonStyle(.borderedProminent)
                Button {
                    store.generateOTAToken()
                } label: {
                    Label("生成 OTA Token", systemImage: "key")
                }
                .buttonStyle(.bordered)
            }
            Text("如果 security level 是 open_lan_alpha，建议先设置 OTA Token。")
                .font(.caption)
                .foregroundStyle(.secondary)
            Spacer()
        }
    }
}

private struct WizardFinishStep: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                PanelTitle("最终检查", systemImage: "checklist")
                Spacer()
                Button {
                    Task { await store.runDiagnostics() }
                } label: {
                    Label("运行诊断", systemImage: "play.circle")
                }
                .buttonStyle(.borderedProminent)
            }
            Text(store.diagnosticReport.items.isEmpty ? "还没有运行诊断。" : store.diagnosticReport.summary)
                .font(.title3.weight(.semibold))
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 8) {
                    ForEach(store.diagnosticReport.items) { item in
                        HStack {
                            StatusPill(text: item.status.label, isOn: item.status == .pass)
                            VStack(alignment: .leading) {
                                Text(item.title)
                                Text(item.detail)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            Spacer()
                        }
                        .padding(8)
                        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 10))
                    }
                }
            }
        }
        .task {
            if store.diagnosticReport.items.isEmpty {
                await store.runDiagnostics()
            }
        }
    }
}

private struct HeaderView: View {
    let section: ConsoleSection

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: section.systemImage)
                .font(.system(size: 28, weight: .semibold))
                .symbolRenderingMode(.hierarchical)
                .frame(width: 44, height: 44)
                .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))

            VStack(alignment: .leading, spacing: 3) {
                Text(section.title)
                    .font(.system(size: 28, weight: .semibold, design: .rounded))
                Text(section.subtitle)
                    .font(.callout)
                    .foregroundStyle(.secondary)
            }

            Spacer()
        }
    }
}

private struct ScreenComposerPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    PanelTitle("输入内容", systemImage: "text.cursor")

                    TextEditor(text: $store.text)
                        .font(.system(size: 16))
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .frame(minHeight: 220)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(.quaternary, lineWidth: 1)
                        }

                    Picker("样式", selection: $store.style) {
                        ForEach(ConsoleStyle.allCases) { style in
                            Text(style.rawValue).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)

                    HStack {
                        Label("显示时长", systemImage: "timer")
                            .foregroundStyle(.secondary)
                        Spacer()
                        TextField("Duration", value: $store.durationMs, format: .number)
                            .frame(width: 96)
                            .textFieldStyle(.roundedBorder)
                        Text("ms").foregroundStyle(.secondary)
                    }

                    Button {
                        Task { await store.sendToDevice() }
                    } label: {
                        Label("发送到开发板", systemImage: "paperplane.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(store.isSending)
                }
            }

            VStack(spacing: 18) {
                PreviewCanvasView(image: store.bitmap.previewImage)
                    .onChange(of: store.text) { _ in store.renderPreview() }
                    .onChange(of: store.style) { _ in store.renderPreview() }

                ScenePresetPanel(store: store)
                DisplayQueuePanel(store: store)
                LogPanel(store: store, category: .display)
            }
            .frame(minWidth: 360)
        }
    }
}

private struct ScenePresetPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                PanelTitle("场景预设", systemImage: "rectangle.3.group")
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 110), spacing: 8)], spacing: 8) {
                    ForEach(ScenePresetLibrary.presets) { preset in
                        Button {
                            Task { await store.sendScenePreset(preset) }
                        } label: {
                            VStack(spacing: 4) {
                                Text(preset.title)
                                    .lineLimit(1)
                                Text(preset.mood)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }
                Text("第一阶段由 Mac App 渲染 128x64 bitmap，再通过现有 bitmap topic 发送。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct DeepSeekPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        HStack(alignment: .top, spacing: 18) {
            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    PanelTitle("DeepSeek 设置", systemImage: "key")

                    SecureField("DeepSeek API Key", text: $store.deepSeekAPIKey)
                        .textFieldStyle(.roundedBorder)

                    TextField("Model", text: $store.deepSeekModel)
                        .textFieldStyle(.roundedBorder)

                    TextEditor(text: $store.prompt)
                        .font(.system(size: 16))
                        .scrollContentBackground(.hidden)
                        .padding(10)
                        .frame(minHeight: 150)
                        .background(Color(nsColor: .textBackgroundColor).opacity(0.72), in: RoundedRectangle(cornerRadius: 12))
                        .overlay {
                            RoundedRectangle(cornerRadius: 12)
                                .stroke(.quaternary, lineWidth: 1)
                        }

                    Button {
                        Task { await store.askDeepSeek() }
                    } label: {
                        if store.isDeepSeekRunning {
                            ProgressView().controlSize(.small)
                        }
                        Text("发送并流式上屏")
                            .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(.borderedProminent)
                    .controlSize(.large)
                    .disabled(store.isDeepSeekRunning || store.prompt.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                    Text("回复会被限制为短句，并持续滚动到 OLED。API Key 只在本机 App 内输入使用。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .frame(minWidth: 330)

            GlassPanel {
                VStack(alignment: .leading, spacing: 14) {
                    PanelTitle("对话输出", systemImage: "bubble.left.and.bubble.right")
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 10) {
                            ForEach(store.chatMessages) { message in
                                ChatBubble(message: message)
                            }
                        }
                    }
                    .frame(minHeight: 360)
                }
            }
        }
    }
}

private struct PerformancePanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            LazyVGrid(columns: [GridItem(.adaptive(minimum: 210), spacing: 14)], spacing: 14) {
                MetricCard(title: "CPU", value: "\(store.performance.cpuPct)%", detail: "当前前台：\(store.performance.app)", systemImage: "cpu")
                MetricCard(title: "CPU 温度", value: store.performance.tempC.map { "\($0)C" } ?? "--", detail: store.performance.thermalSource, systemImage: "thermometer.medium")
                MetricCard(title: "内存", value: "\(store.performance.memPct)%", detail: "\(String(format: "%.1f", store.performance.memoryUsedGB)) / \(String(format: "%.1f", store.performance.memoryTotalGB)) GB", systemImage: "memorychip")
                MetricCard(title: "存储", value: "\(Int(storagePct(store.performance)))%", detail: "\(String(format: "%.0f", store.performance.storageUsedGB)) / \(String(format: "%.0f", store.performance.storageTotalGB)) GB", systemImage: "internaldrive")
            }

            GlassPanel {
                HStack {
                    VStack(alignment: .leading, spacing: 5) {
                        PanelTitle("Mac 当前消息", systemImage: "macbook")
                        Text("更新时间 \(store.performance.updatedAt.formatted(date: .omitted, time: .standard))，idle \(store.performance.idleS)s")
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button {
                        Task { await store.refreshPerformance() }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                    Button {
                        Task { await store.showPerformanceOnOLED() }
                    } label: {
                        Label("显示到 OLED", systemImage: "display")
                    }
                    .buttonStyle(.borderedProminent)
                }
            }

            LogPanel(store: store, category: .app)
        }
    }

    private func storagePct(_ snapshot: MacPerformanceSnapshot) -> Double {
        guard snapshot.storageTotalGB > 0 else { return 0 }
        return snapshot.storageUsedGB / snapshot.storageTotalGB * 100
    }
}

private struct DevicePanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            DeviceStatusPanel(store: store)

            HStack(alignment: .top, spacing: 18) {
                GlassPanel {
                    VStack(alignment: .leading, spacing: 14) {
                        PanelTitle("设备控制", systemImage: "power")
                        Text("这些是软控制：ESP32 必须供电。物理断电后 App 不能隔空开机。")
                            .font(.caption)
                            .foregroundStyle(.secondary)

                        HStack {
                            Button {
                                Task { await store.wakeDevice() }
                            } label: {
                                Label("唤醒屏幕", systemImage: "sun.max")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.borderedProminent)

                            Button {
                                Task { await store.startConfigPortal() }
                            } label: {
                                Label("开启配网热点 10 分钟", systemImage: "wifi.router")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        HStack {
                            Button {
                                Task { await store.screenOffDevice() }
                            } label: {
                                Label("熄屏", systemImage: "moon")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                Task { await store.stopConfigPortal() }
                            } label: {
                                Label("关闭配置热点", systemImage: "wifi.slash")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        Button {
                            Task { await store.clearSceneDevice() }
                        } label: {
                            Label("回到表情", systemImage: "face.smiling")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        Button {
                            Task { await store.testPatternDevice() }
                        } label: {
                            Label("显示测试图", systemImage: "rectangle.checkered")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)

                        HStack {
                            Button {
                                store.copyCurrentDeviceStatus()
                            } label: {
                                Label("复制当前状态", systemImage: "doc.on.doc")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)

                            Button {
                                Task { await store.exportDiagnostics() }
                            } label: {
                                Label("导出诊断包", systemImage: "square.and.arrow.down")
                                    .frame(maxWidth: .infinity)
                            }
                            .buttonStyle(.bordered)
                        }

                        Button(role: .destructive) {
                            Task { await store.rebootDevice() }
                        } label: {
                            Label("重启 ESP32", systemImage: "restart")
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.bordered)
                    }
                }

                GlassPanel {
                    VStack(alignment: .leading, spacing: 14) {
                        PanelTitle("当前 Mac MQTT", systemImage: "network")
                        TextField("Mac MQTT IP", text: $store.macMqttHost)
                            .textFieldStyle(.roundedBorder)
                        HStack {
                            Text("Port").foregroundStyle(.secondary)
                            TextField("1883", value: $store.mqttPort, format: .number)
                                .textFieldStyle(.roundedBorder)
                                .frame(width: 100)
                        }
                        Text("Mac 重启或换网络后，如果 IP 变化，把这里改成当前 Mac 局域网 IP。")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                        if !store.currentMacIPHint.isEmpty, store.currentMacIPHint != store.macMqttHost {
                            Text("检测到当前 Mac IP：\(store.currentMacIPHint)，与 MQTT_HOST 不一致。")
                                .font(.caption)
                                .foregroundStyle(.orange)
                            Button {
                                store.applyDetectedMacIP(store.currentMacIPHint)
                            } label: {
                                Label("使用当前 Mac IP", systemImage: "checkmark.circle")
                            }
                            .buttonStyle(.bordered)
                        }
                        Toggle("自动下发新的 MQTT_HOST", isOn: $store.autoUpdateMQTTHost)
                            .toggleStyle(.checkbox)
                    }
                }
            }

            OTAUpdatePanel(store: store)
            TestWidgetsPanel(store: store)

            GlassPanel {
                NetworkOnboardingPanel(store: store)
            }

            LogPanel(store: store, category: .device)
        }
    }
}

private struct OTAUpdatePanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    PanelTitle("固件 OTA", systemImage: "arrow.up.doc")
                    Spacer()
                    StatusPill(text: store.otaStatus.otaSupported ? "SUPPORTED" : "CHECK", isOn: store.otaStatus.otaSupported)
                }
                Text("当前版本使用 multipart/form-data 上传。Token 为空时仅适合可信局域网；写入 Token 后上传必须带 X-OTA-Token。进度为阶段进度。")
                    .font(.caption)
                    .foregroundStyle(.secondary)

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 10)], spacing: 10) {
                    DeviceFact(title: "FW", value: store.otaStatus.fwVersion)
                    DeviceFact(title: "Security", value: store.otaStatus.securityLevel)
                    DeviceFact(title: "Token", value: store.otaStatus.tokenRequired ? "required" : "open")
                    DeviceFact(title: "Last OTA", value: store.otaStatus.lastOTAResult)
                    DeviceFact(title: "Free heap", value: "\(store.otaStatus.freeHeap)")
                    DeviceFact(title: "Sketch", value: "\(store.otaStatus.sketchSize)")
                    DeviceFact(title: "Free space", value: "\(store.otaStatus.freeSketchSpace)")
                }

                SecureField("OTA Token", text: $store.otaToken)
                    .textFieldStyle(.roundedBorder)
                HStack {
                    Button {
                        store.generateOTAToken()
                    } label: {
                        Label("生成随机 Token", systemImage: "key")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        Task { await store.writeOTATokenToDevice() }
                    } label: {
                        Label("写入 OTA Token 到设备", systemImage: "lock.shield")
                    }
                    .buttonStyle(.bordered)
                    .disabled(store.isOTAWorking || store.otaToken.trimmingCharacters(in: .whitespacesAndNewlines).count < 8)
                }

                ProgressView(value: store.otaProgress)
                    .opacity(store.isOTAWorking || store.otaProgress > 0 ? 1 : 0.35)
                Text(store.otaMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)

                HStack {
                    Button {
                        Task { await store.queryOTAStatus() }
                    } label: {
                        Label("查询 OTA 状态", systemImage: "magnifyingglass")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        store.chooseFirmwareFile()
                    } label: {
                        Label(store.otaSelectedFile?.lastPathComponent ?? "选择 .bin", systemImage: "doc")
                    }
                    .buttonStyle(.bordered)

                    Button {
                        Task { await store.uploadFirmwareOTA() }
                    } label: {
                        Label("上传固件", systemImage: "arrow.up.circle")
                    }
                    .buttonStyle(.borderedProminent)
                    .disabled(store.isOTAWorking || store.otaSelectedFile == nil || (store.otaStatus.tokenRequired && store.otaToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty))
                }
            }
        }
    }
}

private struct TestWidgetsPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 12) {
                PanelTitle("测试表情 / 小组件", systemImage: "face.smiling")
                Text("文字测试")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                HStack {
                    ForEach(["happy", "focus", "hot", "offline", "thinking"], id: \.self) { mood in
                        Button("文字 \(mood)") {
                            Task { await store.sendTestExpression(mood) }
                        }
                        .buttonStyle(.bordered)
                    }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Expression Engine 测试")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 118), spacing: 8)], spacing: 8) {
                        Button("Focus Code") {
                            Task { await store.sendExpressionPreset(title: "Focus Code", mode: "coding", mood: "focus", energy: 70, attention: 92, stress: 25, accessory: "code", motion: "breathe", reason: "manual focus/code test", ttlMs: 60_000) }
                        }
                        Button("Music Bounce") {
                            Task { await store.sendExpressionPreset(title: "Music Bounce", mode: "music", mood: "happy", energy: 78, attention: 55, stress: 8, accessory: "music", motion: "bounce", reason: "manual music/bounce test", ttlMs: 60_000) }
                        }
                        Button("Night Sleepy") {
                            Task { await store.sendExpressionPreset(title: "Night Sleepy", mode: "night", mood: "sleepy", energy: 24, attention: 30, stress: 5, accessory: "moon", motion: "slow_blink", reason: "manual night/sleepy test", ttlMs: 60_000) }
                        }
                        Button("Wi-Fi Alert") {
                            Task { await store.sendExpressionPreset(title: "Wi-Fi Alert", mode: "networkError", mood: "confused", energy: 45, attention: 90, stress: 70, accessory: "wifi", motion: "alert", reason: "manual wifi alert test", ttlMs: 60_000) }
                        }
                        Button("Heat Alert") {
                            Task { await store.sendExpressionPreset(title: "Heat Alert", mode: "thermalAlert", mood: "hot", energy: 62, attention: 95, stress: 82, accessory: "heat", motion: "alert", reason: "manual heat alert test", ttlMs: 60_000) }
                        }
                        Button("OTA Progress") {
                            Task { await store.sendExpressionPreset(title: "OTA Progress", mode: "ota", mood: "thinking", energy: 45, attention: 92, stress: 35, accessory: "ota", motion: "progress", reason: "manual ota progress test", ttlMs: 60_000) }
                        }
                        Button("Idle Calm") {
                            Task { await store.sendExpressionPreset(title: "Idle Calm", mode: "normal", mood: "happy", energy: 42, attention: 38, stress: 5, accessory: "none", motion: "breathe", reason: "manual idle calm test", ttlMs: 60_000) }
                        }
                        Button("Calendar Quiet") {
                            Task { await store.sendExpressionPreset(title: "Calendar Quiet", mode: "calendar", mood: "focus", energy: 48, attention: 70, stress: 12, accessory: "calendar", motion: "slow_blink", reason: "manual calendar quiet test", ttlMs: 60_000) }
                        }
                        Button("Mac Stale") {
                            Task { await store.sendExpressionPreset(title: "Mac Stale", mode: "networkError", mood: "confused", energy: 44, attention: 86, stress: 62, accessory: "wifi", motion: "alert", reason: "Mac stale simulated", ttlMs: 60_000) }
                        }
                        Button("Sim Playing Music") {
                            Task { await store.sendExpressionPreset(title: "Sim Playing Music", mode: "music", mood: "happy", energy: 70, attention: 52, stress: 8, accessory: "music", motion: "bounce", reason: "simulated active playback", ttlMs: 60_000) }
                        }
                        Button("Sim Music Paused") {
                            store.recordExpressionSkipped(mode: .music, reason: "Apple Music is open but no active playback was detected.")
                        }
                        Button("Sim Long Idle") {
                            Task { await store.sendExpressionPreset(title: "Sim Long Idle", mode: "normal", mood: "happy", energy: 34, attention: 30, stress: 3, accessory: "none", motion: "breathe", reason: "simulated long idle calm", ttlMs: 60_000, priority: 20) }
                        }
                        Button("Sim Meeting Soon") {
                            Task { await store.sendExpressionPreset(title: "Sim Meeting Soon", mode: "meeting", mood: "quiet", energy: 36, attention: 74, stress: 16, accessory: "calendar", motion: "slow_blink", reason: "simulated meeting in 12 minutes", ttlMs: 60_000, priority: 65) }
                        }
                        Button("Clear Expression") {
                            Task { await store.clearExpression() }
                        }
                    }
                    .buttonStyle(.bordered)
                }
                Button {
                    Task { await store.sendMetricDashboardWidget() }
                } label: {
                    Label("发送 Mac 状态 Dashboard", systemImage: "gauge.with.dots.needle.67percent")
                }
                .buttonStyle(.borderedProminent)
                HStack {
                    Button("App 卡片") { Task { await store.showAppContextCard() } }
                    Button("音乐卡片") { Task { await store.showMusicCard() } }
                    Button("日程卡片") { Task { await store.showCalendarCard() } }
                }
                .buttonStyle(.bordered)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 130), spacing: 8)], spacing: 8) {
                    Button("Focus Timer") { Task { await store.showFocusTimerWidget() } }
                    Button("Reminder Card") { Task { await store.showReminderWidget() } }
                    Button("Telegram Toast") { Task { await store.showTelegramToastWidget() } }
                    Button("System Alert") { Task { await store.showSystemAlertWidget() } }
                    Button("Build Status") { Task { await store.showBuildStatusWidget() } }
                }
                .buttonStyle(.bordered)
                Text("Reminder Card 当前使用测试数据；Reminders 权限接入待完成。")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
        }
    }
}

private struct DeviceStatusPanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    PanelTitle("设备状态", systemImage: "dot.radiowaves.left.and.right")
                    Spacer()
                    StatusPill(text: store.deviceStatus.online ? "ONLINE" : "OFFLINE", isOn: store.deviceStatus.online)
                    Button {
                        Task { await store.refreshDeviceStatus() }
                    } label: {
                        Label("刷新", systemImage: "arrow.clockwise")
                    }
                    .disabled(store.isDeviceStatusRefreshing)
                }

                LazyVGrid(columns: [GridItem(.adaptive(minimum: 135), spacing: 10)], spacing: 10) {
                    DeviceFact(title: "Firmware", value: store.deviceStatus.firmware)
                    DeviceFact(title: "IP", value: store.deviceStatus.ip)
                    DeviceFact(title: "RSSI", value: store.deviceStatus.rssi)
                    DeviceFact(title: "MQTT", value: store.deviceStatus.mqttConnected)
                    DeviceFact(title: "MQTT Host", value: store.deviceStatus.mqttHost)
                    DeviceFact(title: "MacLink", value: store.deviceStatus.macLink)
                    DeviceFact(title: "Lock", value: store.deviceStatus.lockState)
                    DeviceFact(title: "NetReason", value: store.deviceStatus.networkReason)
                    DeviceFact(title: "Mood", value: store.deviceStatus.mood)
                    DeviceFact(title: "Scene", value: store.deviceStatus.scene)
                    DeviceFact(title: "Screen", value: store.deviceStatus.screenOn)
                    DeviceFact(title: "Fan", value: "\(store.deviceStatus.fanPct)%")
                    DeviceFact(title: "Uptime", value: store.deviceStatus.uptimeMs)
                    DeviceFact(title: "Heap", value: store.deviceStatus.heap)
                    DeviceFact(title: "Config AP", value: store.deviceStatus.configPortal)
                    DeviceFact(title: "AP Reason", value: store.deviceStatus.configPortalReason)
                    DeviceFact(title: "AP Age", value: store.deviceStatus.configPortalAgeLabel)
                    DeviceFact(title: "AP Timeout", value: store.deviceStatus.configPortalTimeoutLabel)
                    DeviceFact(title: "Screen off", value: store.deviceStatus.screenOffReason)
                    DeviceFact(title: "Mac age", value: store.deviceStatus.lastMacStateAgeMs)
                    DeviceFact(title: "Temp seen", value: store.deviceStatus.tempSeen)
                    DeviceFact(title: "Expr Mood", value: store.deviceStatus.expressionMood)
                    DeviceFact(title: "Expr Energy", value: store.deviceStatus.expressionEnergy)
                    DeviceFact(title: "Expr Attention", value: store.deviceStatus.expressionAttention)
                    DeviceFact(title: "Expr Stress", value: store.deviceStatus.expressionStress)
                    DeviceFact(title: "Expr Accessory", value: store.deviceStatus.expressionAccessory)
                    DeviceFact(title: "Expr Motion", value: store.deviceStatus.expressionMotion)
                    DeviceFact(title: "Expr Source", value: store.deviceStatus.expressionSource)
                    DeviceFact(title: "Expr Priority", value: store.deviceStatus.expressionPriority)
                    DeviceFact(title: "Expr Personality", value: store.deviceStatus.expressionPersonality)
                    DeviceFact(title: "Expr Transition", value: store.deviceStatus.expressionTransition)
                    DeviceFact(title: "Last Clear", value: store.deviceStatus.expressionLastClearReason)
                    DeviceFact(title: "Expr Age", value: store.deviceStatus.expressionAgeMs)
                    DeviceFact(title: "Expr TTL", value: store.deviceStatus.expressionTtlMs)
                    DeviceFact(title: "Expr Left", value: store.deviceStatus.expressionTtlRemainingLabel)
                    DeviceFact(title: "Expr Expired", value: store.deviceStatus.expressionExpired)
                    DeviceFact(title: "Expr Reason", value: store.deviceStatus.expressionReason)
                    DeviceFact(title: "Display Source", value: store.deviceStatus.displaySource)
                    DeviceFact(title: "Last Display", value: store.deviceStatus.lastDisplaySource)
                    DeviceFact(title: "Last Command", value: store.deviceStatus.lastCommandSource)
                    DeviceFact(title: "Manual Age", value: store.deviceStatus.lastManualActionAgeMs)
                }

                Text("Reason: \(store.deviceStatus.reason)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                Text(store.expressionHumanSummary())
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(3)
            }
        }
    }
}

private struct DisplayQueuePanel: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    PanelTitle("显示队列", systemImage: "rectangle.stack")
                    Spacer()
                    Button {
                        store.clearDisplayQueue()
                    } label: {
                        Label("清空", systemImage: "xmark.circle")
                    }
                    .disabled(store.displayQueue.isEmpty)
                }

                if let active = store.activeDisplayItem {
                    HStack {
                        StatusPill(text: "PLAYING", isOn: true)
                        Text("\(active.source.label)：\(active.preview)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                } else {
                    Text("当前无播放任务")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                if !store.displayQueue.isEmpty {
                    ForEach(store.displayQueue.prefix(4)) { item in
                        HStack {
                            Text(item.source.label)
                                .font(.caption.weight(.semibold))
                                .frame(width: 68, alignment: .leading)
                            Text(item.preview)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                            Spacer()
                            Text("\(item.durationMs / 1000)s")
                                .font(.caption2)
                                .foregroundStyle(.tertiary)
                        }
                    }
                }
            }
        }
    }
}

private struct TelegramRemoteCard: View {
    @ObservedObject var store: ConsoleStore

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Label("Telegram Remote", systemImage: "paperplane.circle")
                .font(.headline)

            SecureField("Bot token", text: $store.telegramToken)
                .textFieldStyle(.roundedBorder)

            TextField("允许的 chat_id，多个用逗号分隔", text: $store.telegramAllowedChatId)
                .textFieldStyle(.roundedBorder)
            Toggle("测试模式：允许所有 chat_id", isOn: $store.telegramAllowAllChatsForTesting)
                .toggleStyle(.checkbox)
            Text(store.telegramAllowAllChatsForTesting ? "当前策略：测试允许所有 chat_id。" : "当前策略：仅白名单。未填写 chat_id 时不会执行设备操作。")
                .font(.caption)
                .foregroundStyle(store.telegramAllowAllChatsForTesting ? .orange : .secondary)

            Toggle("启动 App 后自动监听", isOn: $store.telegramAutoStart)
                .toggleStyle(.checkbox)

            Button {
                store.toggleTelegram()
            } label: {
                Label(store.isTelegramRunning ? "停止监听" : "开始监听", systemImage: store.isTelegramRunning ? "stop.fill" : "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.bordered)

            Text("/show 文字  /ask 问题  /status  /device  /wake  /screen_off  /repair")
                .font(.caption)
                .foregroundStyle(.secondary)

            DisclosureGroup("最近 Telegram 日志（10 条）") {
                LazyVStack(alignment: .leading, spacing: 5) {
                    ForEach(store.telegramLogs.prefix(10)) { entry in
                        Text(entry.text)
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                            .lineLimit(2)
                    }
                }
            }
            .font(.caption)
        }
        .padding(12)
        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 14))
        .overlay {
            RoundedRectangle(cornerRadius: 14)
                .stroke(.quaternary)
        }
    }
}

private struct StatusPill: View {
    let text: String
    let isOn: Bool

    var body: some View {
        Text(text)
            .font(.caption2.weight(.semibold))
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background((isOn ? Color.green : Color.secondary).opacity(0.16), in: Capsule())
            .foregroundStyle(isOn ? .green : .secondary)
    }
}

private struct DeviceFact: View {
    let title: String
    let value: String

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
                .font(.caption2)
                .foregroundStyle(.secondary)
            Text(value.isEmpty ? "--" : value)
                .font(.system(.callout, design: .rounded).weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.72)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.thinMaterial, in: RoundedRectangle(cornerRadius: 12))
    }
}

private struct GlassPanel<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        content
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .topLeading)
            .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 18))
            .overlay {
                RoundedRectangle(cornerRadius: 18)
                    .stroke(.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: .black.opacity(0.08), radius: 18, y: 8)
    }
}

private struct PanelTitle: View {
    let title: String
    let systemImage: String

    init(_ title: String, systemImage: String) {
        self.title = title
        self.systemImage = systemImage
    }

    var body: some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 16, weight: .semibold))
    }
}

private struct ChatBubble: View {
    let message: ChatMessage

    var body: some View {
        HStack {
            if message.role == .user { Spacer(minLength: 40) }
            Text(message.text)
                .font(.system(size: 14))
                .padding(.horizontal, 12)
                .padding(.vertical, 9)
                .background(background, in: RoundedRectangle(cornerRadius: 14))
                .foregroundStyle(message.role == .system ? .secondary : .primary)
            if message.role != .user { Spacer(minLength: 40) }
        }
    }

    private var background: AnyShapeStyle {
        switch message.role {
        case .user: return AnyShapeStyle(.blue.opacity(0.18))
        case .assistant: return AnyShapeStyle(.regularMaterial)
        case .system: return AnyShapeStyle(.quaternary)
        }
    }
}

private struct MetricCard: View {
    let title: String
    let value: String
    let detail: String
    let systemImage: String

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Label(title, systemImage: systemImage)
                        .font(.headline)
                    Spacer()
                }
                Text(value)
                    .font(.system(size: 34, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                Text(detail)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }
        }
    }
}

private struct LogPanel: View {
    @ObservedObject var store: ConsoleStore
    var category: AppLogCategory?
    @State private var showRecent = false

    var body: some View {
        GlassPanel {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    PanelTitle(category.map { "\($0.label) 日志" } ?? "运行日志", systemImage: "list.bullet.rectangle")
                    Spacer()
                    Button(showRecent ? "隐藏" : "显示最近 10 条") {
                        showRecent.toggle()
                    }
                    .buttonStyle(.bordered)
                    Button("导出本板块") {
                        store.exportLogs(category: category)
                    }
                    .buttonStyle(.bordered)
                    Button("导出全部") {
                        store.exportLogs()
                    }
                    .buttonStyle(.bordered)
                }

                let summary = store.logSummary(category: category)
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 145), spacing: 10)], spacing: 10) {
                    DeviceFact(title: "日志数量", value: "\(summary.count)")
                    DeviceFact(title: "Warnings", value: "\(summary.warnings)")
                    DeviceFact(title: "Errors", value: "\(summary.errors)")
                }
                Text("最近重要事件：\(summary.latestImportant)")
                    .font(.caption)
                    .foregroundStyle(summary.errors > 0 ? .red : (summary.warnings > 0 ? .orange : .secondary))
                    .lineLimit(2)

                if showRecent {
                    VStack(alignment: .leading, spacing: 5) {
                        ForEach(store.logsFor(category).prefix(10)) { entry in
                            Text(entry.line)
                                .font(.system(.caption, design: .monospaced))
                                .foregroundStyle(color(for: entry.level))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .lineLimit(3)
                        }
                        if store.logsFor(category).isEmpty {
                            Text("暂无日志")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
            }
        }
    }

    private func color(for level: AppLogLevel) -> Color {
        switch level {
        case .info: return .secondary
        case .success: return .green
        case .warning: return .orange
        case .error: return .red
        }
    }
}
