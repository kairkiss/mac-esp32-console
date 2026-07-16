import AppKit
import Foundation
import UniformTypeIdentifiers

@MainActor
final class ConsoleStore: ObservableObject {
    let appVersion = "v7.1.0-rc3-dev"
    @Published var selection: ConsoleSection = .home

    @Published var nodeRedURL = "http://127.0.0.1:1880" { didSet { savePreference(nodeRedURL, for: "nodeRedURL") } }
    @Published var text = "你好，卞恺" { didSet { savePreference(text, for: "lastScreenText") } }
    @Published var durationMs = 6000 { didSet { savePreference(durationMs, for: "durationMs") } }
    @Published var style: ConsoleStyle = .bubble { didSet { savePreference(style.rawValue, for: "style") } }
    @Published var bitmap = OLEDRenderer.render(text: "你好，卞恺", style: .bubble)
    @Published var isSending = false

    @Published var deepSeekAPIKey = "" { didSet { saveSecret(deepSeekAPIKey, account: "deepSeekAPIKey") } }
    @Published var deepSeekModel = "deepseek-chat" { didSet { savePreference(deepSeekModel, for: "deepSeekModel") } }
    @Published var prompt = ""
    @Published var chatMessages: [ChatMessage] = [
        ChatMessage(role: .system, text: "DeepSeek 会用短句流式显示到 OLED。")
    ]
    @Published var isDeepSeekRunning = false
    @Published var liveAssistantText = ""

    @Published var performance = MacPerformanceSnapshot()
    @Published var isPerformanceRefreshing = false
    @Published var macContext = MacContextSnapshot()

    @Published var telegramToken = "" { didSet { saveSecret(telegramToken, account: "telegramToken") } }
    @Published var telegramAllowedChatId = "" { didSet { savePreference(telegramAllowedChatId, for: "telegramAllowedChatId") } }
    @Published var telegramAutoStart = false { didSet { savePreference(telegramAutoStart, for: "telegramAutoStart") } }
    @Published var telegramAllowAllChatsForTesting = false { didSet { savePreference(telegramAllowAllChatsForTesting, for: "telegramAllowAllChatsForTesting") } }
    @Published var isTelegramRunning = false
    @Published var telegramLogs: [TelegramLogEntry] = []

    @Published var deviceStatus = DeviceStatusSnapshot()
    @Published var isDeviceStatusRefreshing = false
    @Published var diagnosticReport = DiagnosticReport()
    @Published var isDiagnosticsRunning = false
    @Published var isRepairingConnection = false
    @Published var setupWizardPresented = false
    @Published var setupCompleted = false { didSet { savePreference(setupCompleted, for: "setupCompleted") } }
    @Published var displayQueue: [DisplayQueueItem] = []
    @Published var activeDisplayItem: DisplayQueueItem?

    @Published var wifiSSID = "" { didSet { savePreference(wifiSSID, for: "wifiSSID") } }
    @Published var wifiPassword = "" { didSet { saveSecret(wifiPassword, account: "wifiPassword") } }
    @Published var macMqttHost = "192.168.1.100" { didSet { savePreference(macMqttHost, for: "macMqttHost") } }
    @Published var mqttPort = 1883 { didSet { savePreference(mqttPort, for: "mqttPort") } }
    @Published var configPortalURL = "http://192.168.4.1" { didSet { savePreference(configPortalURL, for: "configPortalURL") } }
    @Published var isDeviceBusy = false
    @Published var autoUpdateMQTTHost = false { didSet { savePreference(autoUpdateMQTTHost, for: "autoUpdateMQTTHost") } }
    @Published var currentMacIPHint = ""
    @Published var currentMacSSID = "--"
    @Published var macIPCandidates: [LocalIPv4Candidate] = []
    @Published var onboardingPhase: NetworkOnboardingPhase = .idle
    @Published var onboardingMessage = "点击检查，App 会自动选择在线写入或设备热点。"
    @Published var portalStatus: SetupPortalStatus?
    @Published var nearbyWiFiNetworks: [NearbyWiFiNetwork] = []
    @Published var networkTransitionEvents: [NetworkTransitionEvent] = []
    @Published var openWiFiNetwork = false
    @Published var autoJoinTargetWiFi = true { didSet { savePreference(autoJoinTargetWiFi, for: "autoJoinTargetWiFi") } }
    let bleProvisioningService = BLEProvisioningService()
    @Published var otaStatus = OTAStatusSnapshot.empty
    @Published var otaSelectedFile: URL?
    @Published var otaProgress = 0.0
    @Published var otaMessage = "未检查"
    @Published var isOTAWorking = false
    @Published var otaToken = "" { didSet { saveSecret(otaToken, account: "otaToken") } }
    @Published var displayAutomationEnabled = true { didSet { savePreference(displayAutomationEnabled, for: "displayAutomationEnabled") } }
    @Published var automationCodingEnabled = true { didSet { savePreference(automationCodingEnabled, for: "automationCodingEnabled") } }
    @Published var automationMusicEnabled = true { didSet { savePreference(automationMusicEnabled, for: "automationMusicEnabled") } }
    @Published var automationCalendarEnabled = true { didSet { savePreference(automationCalendarEnabled, for: "automationCalendarEnabled") } }
    @Published var automationNightEnabled = true { didSet { savePreference(automationNightEnabled, for: "automationNightEnabled") } }
    @Published var automationNetworkEnabled = true { didSet { savePreference(automationNetworkEnabled, for: "automationNetworkEnabled") } }
    @Published var automationPausedUntil: Date?
    @Published var displayEvents: [DisplayEventTimelineEntry] = []
    @Published var companionState = CompanionState()
    @Published var companionTimeline: [CompanionTimelineEvent] = []
    @Published var expressionHealthEvents: [ExpressionHealthEvent] = []
    @Published var timelineFilter: CompanionTimelineFilter = .all
    @Published var manualCompanionMode: CompanionMode?
    @Published var lastShortcutAction = "none"

    @Published var logs: [AppLogEntry] = []

    private var telegramTask: Task<Void, Never>?
    private var performanceTask: Task<Void, Never>?
    private var displayQueueTask: Task<Void, Never>?
    private var lastStreamSend = Date.distantPast
    private var isRestoringPreferences = true
    private var isStartingTelegram = false
    private var automationEngine = DisplayAutomationEngine()
    private var companionOrchestrator = CompanionOrchestrator()
    private var lastNetworkReason = ""
    private var lastLockState = ""
    private var lastEcosystemHealth = MacEcosystemHealth()
    private var hasSeenEcosystemHealth = false
    private var lastManualActionAt: Date?
    private var latestSuppressionReason = ""
    private var otaStatusCheckedAt = Date.distantPast
    private let networkOnboardingService = NetworkOnboardingService()

    init() {
        let defaults = UserDefaults.standard
        nodeRedURL = defaults.string(forKey: "nodeRedURL") ?? nodeRedURL
        text = defaults.string(forKey: "lastScreenText") ?? text
        durationMs = defaults.object(forKey: "durationMs") as? Int ?? durationMs
        if let rawStyle = defaults.string(forKey: "style"), let savedStyle = ConsoleStyle(rawValue: rawStyle) {
            style = savedStyle
        }
        deepSeekAPIKey = KeychainStore.read("deepSeekAPIKey")
        deepSeekModel = defaults.string(forKey: "deepSeekModel") ?? deepSeekModel
        telegramToken = KeychainStore.read("telegramToken")
        telegramAllowedChatId = defaults.string(forKey: "telegramAllowedChatId") ?? telegramAllowedChatId
        telegramAutoStart = defaults.object(forKey: "telegramAutoStart") as? Bool ?? telegramAutoStart
        telegramAllowAllChatsForTesting = defaults.object(forKey: "telegramAllowAllChatsForTesting") as? Bool ?? telegramAllowAllChatsForTesting
        setupCompleted = defaults.object(forKey: "setupCompleted") as? Bool ?? setupCompleted
        wifiSSID = defaults.string(forKey: "wifiSSID") ?? wifiSSID
        wifiPassword = KeychainStore.read("wifiPassword")
        macMqttHost = defaults.string(forKey: "macMqttHost") ?? macMqttHost
        mqttPort = defaults.object(forKey: "mqttPort") as? Int ?? mqttPort
        configPortalURL = defaults.string(forKey: "configPortalURL") ?? configPortalURL
        autoUpdateMQTTHost = defaults.object(forKey: "autoUpdateMQTTHost") as? Bool ?? autoUpdateMQTTHost
        autoJoinTargetWiFi = defaults.object(forKey: "autoJoinTargetWiFi") as? Bool ?? autoJoinTargetWiFi
        otaToken = KeychainStore.read("otaToken")
        displayAutomationEnabled = defaults.object(forKey: "displayAutomationEnabled") as? Bool ?? displayAutomationEnabled
        automationCodingEnabled = defaults.object(forKey: "automationCodingEnabled") as? Bool ?? automationCodingEnabled
        automationMusicEnabled = defaults.object(forKey: "automationMusicEnabled") as? Bool ?? automationMusicEnabled
        automationCalendarEnabled = defaults.object(forKey: "automationCalendarEnabled") as? Bool ?? automationCalendarEnabled
        automationNightEnabled = defaults.object(forKey: "automationNightEnabled") as? Bool ?? automationNightEnabled
        bleProvisioningService.eventHandler = { [weak self] title, detail, success in
            self?.recordNetworkTransition(success ? .detecting : .failed, title: title, detail: detail, success: success)
        }
        automationNetworkEnabled = defaults.object(forKey: "automationNetworkEnabled") as? Bool ?? automationNetworkEnabled
        bitmap = OLEDRenderer.render(text: text, style: style)
        isRestoringPreferences = false
        log("Console ready", category: .app, level: .success)
        setupWizardPresented = !setupCompleted
        if telegramAutoStart, !telegramToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            Task { [weak self] in
                try? await Task.sleep(nanoseconds: 800_000_000)
                self?.toggleTelegram()
            }
        }
    }

    deinit {
        telegramTask?.cancel()
        performanceTask?.cancel()
        displayQueueTask?.cancel()
    }

    func startPerformanceLoop() {
        guard performanceTask == nil else { return }
        performanceTask = Task { [weak self] in
            while !Task.isCancelled {
                await self?.refreshPerformance()
                await self?.refreshMacContext()
                await self?.refreshDeviceStatus()
                await self?.queryOTAStatusIfNeeded()
                await self?.checkMacIPDrift()
                await self?.evaluateCompanionAutomation()
                try? await Task.sleep(nanoseconds: 3_000_000_000)
            }
        }
    }

    func renderPreview() {
        bitmap = OLEDRenderer.render(text: text, style: style)
    }

    func sendToDevice() async {
        renderPreview()
        enqueueDisplayText(text, style: style, durationMs: durationMs, source: .console)
    }

    func askDeepSeek() async {
        let key = deepSeekAPIKey.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = prompt.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !key.isEmpty else {
            log("DeepSeek API key is empty", category: .app, level: .warning)
            return
        }
        guard !input.isEmpty else { return }

        isDeepSeekRunning = true
        liveAssistantText = ""
        chatMessages.append(ChatMessage(role: .user, text: input))
        chatMessages.append(ChatMessage(role: .assistant, text: ""))
        prompt = ""
        lastStreamSend = .distantPast

        do {
            try await NodeRedClient(baseURL: nodeRedURL).sendScene("thinking", durationMs: 12000, source: "deepseek")
            let client = DeepSeekClient(apiKey: key, model: deepSeekModel)
            try await client.streamReply(prompt: input) { [weak self] delta in
                guard let self else { return }
                self.liveAssistantText += delta
                self.chatMessages[self.chatMessages.count - 1].text = self.liveAssistantText
                Task { await self.streamAssistantToOLED(force: false) }
            }
            enqueueDisplayText(liveAssistantText, style: .full, durationMs: max(6000, durationMs), source: .deepseek)
            log("DeepSeek response complete", category: .display, level: .success)
        } catch {
            log("DeepSeek failed", detail: error.localizedDescription, category: .display, level: .error)
            if let last = chatMessages.indices.last, chatMessages[last].role == .assistant {
                chatMessages[last].text = "请求失败：\(error.localizedDescription)"
            }
        }
        isDeepSeekRunning = false
    }

    func refreshPerformance() async {
        isPerformanceRefreshing = true
        performance = await MacPerformanceProvider().snapshot()
        isPerformanceRefreshing = false
    }

    func showPerformanceOnOLED() async {
        bitmap = OLEDWidgetRenderer.renderMetricDashboard(
            cpu: performance.cpuPct,
            mem: performance.memPct,
            temp: performance.tempC,
            fan: deviceStatus.fanPct,
            app: performance.app
        )
        await sendBitmapToOLED(bitmap, durationMs: 7000, source: "performance", logPrefix: "Mac 状态 Dashboard")
    }

    func refreshMacContext() async {
        macContext = await MacContextProvider().snapshot()
        observeEcosystemHealthChange()
    }

    func refreshDeviceStatus() async {
        isDeviceStatusRefreshing = true
        defer { isDeviceStatusRefreshing = false }
        do {
            deviceStatus = try await NodeRedClient(baseURL: nodeRedURL).fetchDeviceStatus()
            observeDeviceStateChange()
        } catch {
            deviceStatus = DeviceStatusSnapshot(
                online: false,
                petState: deviceStatus.petState,
                macState: deviceStatus.macState,
                updatedAt: Date()
            )
        }
    }

    private func queryOTAStatusIfNeeded() async {
        guard deviceStatus.online else { return }
        guard otaStatus.securityLevel == "not_checked" || Date().timeIntervalSince(otaStatusCheckedAt) > 180 else { return }
        await queryOTAStatus(recordTimelineEvent: false)
    }

    func clearDisplayQueue() {
        displayQueue.removeAll()
        log("Display queue cleared", category: .display)
        recordTimeline(source: .user, mode: companionState.mode, title: "清空显示队列", detail: "用户清空手动显示队列", severity: .info)
    }

    func runDiagnostics() async {
        isDiagnosticsRunning = true
        defer { isDiagnosticsRunning = false }
        await refreshDeviceStatus()
        diagnosticReport = await DiagnosticService(nodeRedURL: nodeRedURL).run(deviceStatus: deviceStatus)
        log("Diagnostics complete", detail: diagnosticReport.summary, category: .diagnostics, level: diagnosticReport.hasFailure ? .warning : .success)
    }

    func repairConnection() async {
        guard !isRepairingConnection else { return }
        isRepairingConnection = true
        defer { isRepairingConnection = false }
        await prepareNetworkOnboarding()
    }

    func checkMacIPDrift() async {
        let candidates = await LocalNetworkService().localIPv4Candidates()
        macIPCandidates = candidates
        guard let ip = candidates.first?.address else { return }
        currentMacIPHint = ip
        if autoUpdateMQTTHost && macMqttHost != ip {
            macMqttHost = ip
            log("Mac IP changed; auto updating MQTT_HOST", detail: ip, category: .network, level: .warning)
            if deviceStatus.online {
                await applyNetworkConfigOnline()
            }
        }
    }

    func applyDetectedMacIP(_ ip: String) {
        macMqttHost = ip
        log("Mac MQTT IP set", detail: ip, category: .network, level: .success)
    }

    func finishSetupWizard() {
        setupCompleted = true
        setupWizardPresented = false
        log("Setup wizard completed", category: .app, level: .success)
    }

    func reopenSetupWizard() {
        setupWizardPresented = true
    }

    func toggleTelegram() {
        if isTelegramRunning {
            telegramTask?.cancel()
            telegramTask = nil
            isTelegramRunning = false
            telegramLog("Telegram stopped")
            return
        }

        let token = telegramToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !token.isEmpty else {
            telegramLog("Token is empty")
            return
        }
        guard telegramTask == nil, !isStartingTelegram else {
            telegramLog("Telegram polling is already running")
            return
        }

        isStartingTelegram = true
        isTelegramRunning = true
        telegramLog("Telegram polling started")
        telegramTask = Task { [weak self] in
            await MainActor.run { self?.isStartingTelegram = false }
            await self?.pollTelegram(token: token)
        }
    }

    func wakeDevice() async {
        await sendDeviceAction("wake", label: "Wake", kind: .deviceAction)
    }

    func screenOffDevice() async {
        await sendDeviceAction("screen_off", label: "Screen off", kind: .deviceAction)
    }

    func clearSceneDevice() async {
        await sendDeviceAction("clear_scene", label: "Clear scene", kind: .deviceAction)
    }

    func testPatternDevice() async {
        await sendDeviceAction("test_pattern", label: "Test pattern", kind: .deviceAction)
    }

    func rebootDevice() async {
        await sendDeviceAction("reboot", label: "Reboot", kind: .deviceAction)
    }

    func startConfigPortal() async {
        await sendDeviceAction("config_portal", label: "Config portal", timeoutMs: 600_000, kind: .deviceAction)
        recordNetworkTransition(.portalRequired, title: "已请求开启配置热点", detail: "在线设备将开放 10 分钟 Setup AP")
    }

    func startBLEOnboarding() async {
        onboardingPhase = .detecting
        onboardingMessage = "Mac 会保持当前 Wi-Fi，正在通过蓝牙查找设备。"
        if deviceStatus.online {
            try? await NodeRedClient(baseURL: nodeRedURL).sendDeviceAction("ble_provisioning_on")
        }
        currentMacSSID = await networkOnboardingService.currentSSID() ?? "无法读取"
        bleProvisioningService.startDiscovery()
        recordNetworkTransition(.detecting, title: "启动 BLE 配网", detail: "Mac 保持当前网络，Setup AP 仅作为兜底")
    }

    func connectBLEDevice(_ id: UUID) {
        bleProvisioningService.connect(to: id)
        onboardingMessage = "正在连接设备。首次安全写入时，请输入 OLED 显示的六位配对码。"
    }

    func scanWiFiOverBLE() async {
        do {
            try await bleProvisioningService.requestScan()
            onboardingMessage = "ESP32 正在扫描附近 Wi-Fi；Mac 仍保持当前网络。"
        } catch {
            onboardingMessage = "BLE 扫描未完成：\(error.localizedDescription)"
            recordNetworkTransition(.failed, title: "BLE Wi-Fi 扫描失败", detail: error.localizedDescription, success: false)
        }
    }

    func submitBLEProfile() async {
        let ssid = wifiSSID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ssid.isEmpty else {
            onboardingMessage = "请先选择或输入 Wi-Fi 名称。"
            return
        }
        guard openWiFiNetwork || !wifiPassword.isEmpty else {
            onboardingMessage = "请输入 Wi-Fi 密码；无密码网络请勾选开放网络。"
            return
        }
        let stableHost = await LocalNetworkService().stableBonjourHostname()
        do {
            onboardingPhase = .submitting
            onboardingMessage = "正在通过加密 BLE 通道写入候选网络。密码不会进入日志。"
            try await bleProvisioningService.submitProfile(
                ssid: ssid,
                password: wifiPassword,
                open: openWiFiNetwork,
                priority: 60,
                brokerHostname: stableHost
            )
            onboardingPhase = .verifyingWiFi
            onboardingMessage = "设备正在验证 Wi-Fi、Bonjour、MQTT 和 MacLink。只有全部通过才会显示完成。"
            recordNetworkTransition(.submitting, title: "BLE 候选网络已提交", detail: "SSID: \(ssid) · Broker: \(stableHost.isEmpty ? "Bonjour service" : stableHost)")
        } catch {
            onboardingPhase = .failed
            onboardingMessage = "安全写入未完成：\(error.localizedDescription)"
            recordNetworkTransition(.failed, title: "BLE 配网失败", detail: error.localizedDescription, success: false)
        }
    }

    func selectBLENetwork(_ network: NearbyWiFiNetwork) {
        selectNearbyWiFi(network)
    }

    func refreshBLEProfiles() async {
        do { try await bleProvisioningService.requestProfiles() }
        catch { recordNetworkTransition(.failed, title: "读取 Wi-Fi Profile 失败", detail: error.localizedDescription, success: false) }
    }

    func toggleBLEProfile(_ profile: BLEWiFiProfile) async {
        do { try await bleProvisioningService.setProfile(profile.id, enabled: !profile.enabled) }
        catch { recordNetworkTransition(.failed, title: "更新 Profile 失败", detail: error.localizedDescription, success: false) }
    }

    func adjustBLEProfilePriority(_ profile: BLEWiFiProfile, delta: Int) async {
        do { try await bleProvisioningService.setProfilePriority(profile.id, priority: profile.priority + delta) }
        catch { recordNetworkTransition(.failed, title: "更新 Profile 优先级失败", detail: error.localizedDescription, success: false) }
    }

    func deleteBLEProfile(_ profile: BLEWiFiProfile) async {
        do {
            try await bleProvisioningService.deleteProfile(profile.id)
            recordNetworkTransition(.detecting, title: "已删除 Wi-Fi Profile", detail: profile.ssid)
        } catch {
            recordNetworkTransition(.failed, title: "删除 Profile 失败", detail: error.localizedDescription, success: false)
        }
    }

    func stopConfigPortal() async {
        await sendDeviceAction("config_portal_stop", label: "Stop config portal", kind: .deviceAction)
        recordNetworkTransition(.idle, title: "已请求关闭配置热点", detail: "设备将停止 Setup AP")
    }

    func applyNetworkConfigOnline() async {
        isDeviceBusy = true
        defer { isDeviceBusy = false }
        do {
            try await NodeRedClient(baseURL: nodeRedURL).sendNetworkConfig(
                ssid: wifiSSID,
                password: wifiPassword,
                mqttHost: macMqttHost,
                mqttPort: mqttPort,
                openNetwork: openWiFiNetwork
            )
            log("Network config sent through MQTT; ESP32 will restart", category: .network, level: .success)
        } catch {
            log("Online network config failed", detail: error.localizedDescription, category: .network, level: .error)
        }
    }

    func applyNetworkConfigDirect() async {
        isDeviceBusy = true
        defer { isDeviceBusy = false }
        do {
            try await NodeRedClient(baseURL: nodeRedURL).sendNetworkConfigDirect(
                configURL: configPortalURL,
                ssid: wifiSSID,
                password: wifiPassword,
                mqttHost: macMqttHost,
                mqttPort: mqttPort,
                openNetwork: openWiFiNetwork
            )
            log("Network config sent to setup portal; ESP32 will restart", category: .network, level: .success)
        } catch {
            log("Setup portal config failed", detail: error.localizedDescription, category: .network, level: .error)
        }
    }

    func openConfigPortal() {
        if let url = URL(string: configPortalURL) {
            NSWorkspace.shared.open(url)
        }
    }

    func prepareNetworkOnboarding() async {
        onboardingPhase = .detecting
        onboardingMessage = "正在检查 Mac IP、ESP32 和配置热点。"
        recordNetworkTransition(.detecting, title: "开始检查换网路径", detail: "自动检测在线设备与 Setup AP")

        macIPCandidates = await LocalNetworkService().localIPv4Candidates()
        if let preferred = macIPCandidates.first?.address {
            currentMacIPHint = preferred
            if macMqttHost.isEmpty || macMqttHost == "127.0.0.1" || macMqttHost.hasPrefix("192.168.4.") {
                macMqttHost = preferred
            }
        }

        await refreshDeviceStatus()
        if let status = try? await networkOnboardingService.fetchPortalStatus(configURL: configPortalURL) {
            portalStatus = status
            onboardingPhase = .portalReady
            onboardingMessage = "已连接设备热点，可以扫描并写入新 Wi-Fi。"
            recordNetworkTransition(.portalReady, title: "已检测到配置热点", detail: "192.168.4.1 响应正常")
            return
        }
        portalStatus = nil

        if deviceStatus.online {
            onboardingPhase = .deviceOnline
            onboardingMessage = "ESP32 在线。点击更换 Wi-Fi 后，App 会在线下发并验证新配置。"
            recordNetworkTransition(.deviceOnline, title: "设备在线", detail: "将通过当前 MQTT 连接下发候选配置")
        } else {
            onboardingPhase = .portalRequired
            onboardingMessage = "ESP32 当前离线。请连接 MacESP32-Setup，App 也可以尝试自动连接。"
            recordNetworkTransition(.portalRequired, title: "需要设备热点", detail: "在线命令无法到达离线设备", success: false)
        }
    }

    func connectSetupAP() async {
        onboardingPhase = .joiningPortal
        onboardingMessage = "正在连接 MacESP32-Setup。"
        recordNetworkTransition(.joiningPortal, title: "连接设备热点", detail: "MacESP32-Setup")
        do {
            try await networkOnboardingService.joinSetupAP()
            for _ in 0..<15 {
                try? await Task.sleep(nanoseconds: 800_000_000)
                if let status = try? await networkOnboardingService.fetchPortalStatus(configURL: configPortalURL) {
                    portalStatus = status
                    onboardingPhase = .portalReady
                    onboardingMessage = "设备热点已连接，配网页面响应正常。"
                    recordNetworkTransition(.portalReady, title: "配置热点可用", detail: "192.168.4.1 持续响应")
                    return
                }
            }
            throw NetworkOnboardingError.portalUnavailable
        } catch {
            onboardingPhase = .portalRequired
            onboardingMessage = "自动连接未完成：\(error.localizedDescription) 请在 macOS Wi-Fi 菜单选择 MacESP32-Setup。"
            recordNetworkTransition(.portalRequired, title: "设备热点尚不可达", detail: error.localizedDescription, success: false)
        }
    }

    func scanNearbyWiFi() async {
        onboardingPhase = .scanning
        onboardingMessage = "ESP32 正在扫描附近 Wi-Fi。"
        do {
            nearbyWiFiNetworks = try await networkOnboardingService.scanNetworks(configURL: configPortalURL)
            onboardingPhase = .portalReady
            onboardingMessage = nearbyWiFiNetworks.isEmpty ? "没有扫描到 Wi-Fi，可手动输入名称。" : "已找到 \(nearbyWiFiNetworks.count) 个 Wi-Fi。"
            log("Setup AP Wi-Fi scan complete", detail: "\(nearbyWiFiNetworks.count) network(s)", category: .network, level: .success)
        } catch {
            onboardingPhase = .portalRequired
            onboardingMessage = "扫描失败：\(error.localizedDescription)"
            log("Setup AP Wi-Fi scan failed", detail: error.localizedDescription, category: .network, level: .warning)
        }
    }

    func selectNearbyWiFi(_ network: NearbyWiFiNetwork) {
        wifiSSID = network.ssid
        openWiFiNetwork = !network.secure
        if openWiFiNetwork { wifiPassword = "" }
    }

    func migrateNetwork() async {
        guard !isDeviceBusy else { return }
        let ssid = wifiSSID.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !ssid.isEmpty else {
            onboardingPhase = .failed
            onboardingMessage = "请先选择或输入 Wi-Fi 名称。"
            return
        }
        guard openWiFiNetwork || !wifiPassword.isEmpty else {
            onboardingPhase = .failed
            onboardingMessage = "请输入 Wi-Fi 密码；无密码网络请勾选“这是开放网络”。"
            return
        }

        isDeviceBusy = true
        defer { isDeviceBusy = false }
        await prepareNetworkOnboarding()
        do {
            let targetPassword = openWiFiNetwork ? "" : wifiPassword
            let currentSSID = await networkOnboardingService.currentSSID()
            var usePortal = portalStatus != nil || !deviceStatus.online

            // A target network may assign the Mac a different address. Join it once,
            // then return to the recovery AP so the candidate receives the right host.
            if autoJoinTargetWiFi, currentSSID != ssid {
                if deviceStatus.online && portalStatus == nil {
                    try await NodeRedClient(baseURL: nodeRedURL).sendDeviceAction("config_portal", timeoutMs: 600_000)
                    recordNetworkTransition(.portalRequired, title: "迁移期间保持恢复热点", detail: "设备在线，已预先开启 Setup AP")
                    try? await Task.sleep(nanoseconds: 1_500_000_000)
                }

                onboardingPhase = .verifyingWiFi
                onboardingMessage = "Mac 正在临时连接目标 Wi-Fi，以获取新网络中的正确地址。"
                try await networkOnboardingService.joinWiFi(ssid: ssid, password: targetPassword)
                try? await Task.sleep(nanoseconds: 2_500_000_000)
                guard await networkOnboardingService.currentSSID() == ssid else {
                    throw NetworkOnboardingError.wifiJoinFailed("Mac 未能加入 \(ssid)，请检查密码或信号。设备配置尚未覆盖。")
                }
                macIPCandidates = await LocalNetworkService().localIPv4Candidates()
                guard let targetIP = macIPCandidates.first?.address else {
                    throw NetworkOnboardingError.wifiJoinFailed("Mac 已连接目标 Wi-Fi，但没有取得可供 ESP32 访问的局域网 IPv4。")
                }
                currentMacIPHint = targetIP
                macMqttHost = targetIP
                recordNetworkTransition(.verifyingWiFi, title: "已检测新网络中的 Mac 地址", detail: "\(targetIP)（\(macIPCandidates.first?.interface ?? "Wi-Fi")）")

                await connectSetupAP()
                guard portalStatus != nil else { throw NetworkOnboardingError.portalUnavailable }
                usePortal = true
            }

            guard let mqttHost = preferredMQTTHost() else {
                onboardingPhase = .failed
                onboardingMessage = "没有检测到可供 ESP32 访问的 Mac 局域网 IP。"
                recordNetworkTransition(.failed, title: "缺少 Mac 局域网地址", detail: "已排除回环、热点、VPN 和虚拟接口", success: false)
                return
            }
            macMqttHost = mqttHost
            let requestID = UUID().uuidString
            let command = NetworkConfigCommand(
                ssid: ssid,
                password: targetPassword,
                mqttHost: mqttHost,
                mqttPort: mqttPort,
                openNetwork: openWiFiNetwork,
                requestID: requestID
            )

            onboardingPhase = .submitting
            onboardingMessage = "正在把新 Wi-Fi 和自动检测的 Mac 地址发送给设备。"
            recordNetworkTransition(.submitting, title: "提交候选网络", detail: "SSID: \(ssid), Mac: \(mqttHost):\(mqttPort)")
            if !usePortal {
                try await NodeRedClient(baseURL: nodeRedURL).sendNetworkConfig(
                    ssid: command.ssid,
                    password: command.password,
                    mqttHost: command.mqttHost,
                    mqttPort: command.mqttPort,
                    openNetwork: command.openNetwork,
                    requestID: command.requestID
                )
            } else {
                if portalStatus == nil {
                    await connectSetupAP()
                }
                guard portalStatus != nil else { throw NetworkOnboardingError.portalUnavailable }
                _ = try await networkOnboardingService.submitConfig(configURL: configPortalURL, command: command)
            }
            onboardingPhase = .restarting
            onboardingMessage = "配置已保存为候选项，设备正在重启验证；失败时会自动保留恢复热点。"
            log("Network candidate accepted", detail: "SSID \(ssid), request \(requestID)", category: .network, level: .success)
            try? await Task.sleep(nanoseconds: 2_500_000_000)

            if autoJoinTargetWiFi {
                let currentSSID = await networkOnboardingService.currentSSID()
                if currentSSID != ssid {
                    onboardingMessage = "设备正在验证新网络，Mac 正在连接同一个 Wi-Fi。"
                    try await networkOnboardingService.joinWiFi(ssid: ssid, password: targetPassword)
                    try? await Task.sleep(nanoseconds: 2_500_000_000)
                }
            }
            await verifyNetworkMigration(expectedSSID: ssid, expectedMQTTHost: mqttHost)
        } catch {
            onboardingPhase = .fallback
            onboardingMessage = "新配置未完成：\(error.localizedDescription) 设备会回退或继续开放 Setup AP，可修正后再次提交。"
            log("Network migration failed", detail: error.localizedDescription, category: .network, level: .error)
            recordNetworkTransition(.fallback, title: "换网未完成", detail: error.localizedDescription, success: false)
        }
    }

    private func verifyNetworkMigration(expectedSSID: String, expectedMQTTHost: String) async {
        onboardingPhase = .verifyingWiFi
        onboardingMessage = "正在等待 ESP32 加入 \(expectedSSID)。"
        for attempt in 0..<30 {
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            await refreshDeviceStatus()
            if deviceStatus.online {
                onboardingPhase = .verifyingMQTT
                onboardingMessage = "ESP32 已上线，正在确认 MQTT 和 MacLink。"
                let mqttOK = deviceStatus.mqttConnected == "true" || deviceStatus.mqttConnected == "1"
                let networkOK = deviceStatus.networkReason == "ok"
                let hostOK = deviceStatus.mqttHost == expectedMQTTHost || deviceStatus.mqttHost == "--"
                let macOK = deviceStatus.macLink == "ok" || attempt > 12
                if mqttOK && networkOK && hostOK && macOK {
                    onboardingPhase = .completed
                    onboardingMessage = "换网成功。ESP32 已上线，MQTT 和 MacLink 正常。IP：\(deviceStatus.ip)"
                    portalStatus = nil
                    recordNetworkTransition(.completed, title: "网络迁移完成", detail: "ESP32 \(deviceStatus.ip), MQTT \(expectedMQTTHost):\(mqttPort)")
                    log("Network migration completed", detail: "ESP32 \(deviceStatus.ip)", category: .network, level: .success)
                    return
                }
            }
        }

        if let status = try? await networkOnboardingService.fetchPortalStatus(configURL: configPortalURL) {
            portalStatus = status
            onboardingPhase = .fallback
            let reason = status.fallbackReason.isEmpty ? (status.lastWiFiError.isEmpty ? "设备仍在配网恢复模式" : status.lastWiFiError) : status.fallbackReason
            onboardingMessage = "设备没有完成验证：\(reason)。Setup AP 仍可用，可修改后重试。"
            recordNetworkTransition(.fallback, title: "设备已进入恢复模式", detail: reason, success: false)
        } else {
            onboardingPhase = .failed
            onboardingMessage = "在等待时间内没有确认 ESP32 上线。请连接 MacESP32-Setup 查看状态并重试。"
            recordNetworkTransition(.failed, title: "网络验证超时", detail: "未收到新的 pet/state", success: false)
        }
    }

    private func preferredMQTTHost() -> String? {
        if let selected = macIPCandidates.first(where: { $0.address == macMqttHost }) { return selected.address }
        if isUsableManualMQTTHost(macMqttHost) { return macMqttHost }
        return macIPCandidates.first?.address
    }

    private func isUsableManualMQTTHost(_ value: String) -> Bool {
        let host = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return !host.isEmpty && host != "127.0.0.1" && !host.hasPrefix("127.") && !host.hasPrefix("192.168.4.")
    }

    private func recordNetworkTransition(_ phase: NetworkOnboardingPhase, title: String, detail: String, success: Bool = true) {
        let event = NetworkTransitionEvent(phase: phase, title: title, detail: detail, success: success)
        networkTransitionEvents.insert(event, at: 0)
        networkTransitionEvents = Array(networkTransitionEvents.prefix(200))
        log(title, detail: detail, category: .network, level: success ? .info : .warning, source: "network_onboarding")
        recordTimeline(source: .network, kind: .networkChanged, mode: companionState.mode, title: title, detail: detail, severity: success ? .info : .warning)
    }

    func copyCurrentDeviceStatus() {
        let summary = """
        # Mac-ESP32 Device Status

        ## App
        - Version: \(appVersion)
        - Companion Mode: \(companionState.mode.rawValue)
        - Decision: \(companionState.lastDecisionTitle)
        - Reason: \(companionState.lastDecisionReason)
        - Auto Scene: \(displayAutomationEnabled)
        - Telegram Running: \(isTelegramRunning)
        - Last Error: \(latestWarningOrError())

        ## ESP32
        - Online: \(deviceStatus.online)
        - Firmware: \(deviceStatus.firmware)
        - IP: \(deviceStatus.ip)
        - RSSI: \(deviceStatus.rssi)
        - MQTT: \(deviceStatus.mqttConnected)
        - MQTT Host: \(deviceStatus.mqttHost)
        - MacLink: \(deviceStatus.macLink)
        - Network Reason: \(deviceStatus.networkReason)
        - Mood: \(deviceStatus.mood)
        - Scene: \(deviceStatus.scene)
        - Screen: \(deviceStatus.screenOn)
        - Fan: \(deviceStatus.fanPct)%
        - Temp Seen: \(deviceStatus.tempSeen)
        - Last Mac State Age: \(deviceStatus.lastMacStateAgeMs) ms
        - Last Display Source: \(deviceStatus.lastDisplaySource)
        - Last Command Source: \(deviceStatus.lastCommandSource)
        - Last Manual Action Age: \(deviceStatus.lastManualActionAgeMs) ms
        - Config Portal: \(deviceStatus.configPortal)
        - Config Portal Reason: \(deviceStatus.configPortalReason)
        - Config Portal Age: \(deviceStatus.configPortalAgeLabel)
        - Config Portal Timeout: \(deviceStatus.configPortalTimeoutLabel)
        - Config Portal Remaining: \(deviceStatus.configPortalRemainingLabel)
        - Onboarding State: \(deviceStatus.onboardingState)
        - Wi-Fi SSID: \(deviceStatus.wifiSSID)
        - Wi-Fi Connect State: \(deviceStatus.wifiConnectState)
        - Candidate SSID: \(deviceStatus.candidateSSID)
        - Candidate Pending: \(deviceStatus.candidatePending)
        - MQTT Verification: \(deviceStatus.mqttVerificationState)
        - Config Apply Result: \(deviceStatus.configApplyResult)
        - Fallback Reason: \(deviceStatus.fallbackReason)
        - Last Wi-Fi Error: \(deviceStatus.lastWiFiError)
        - Last Network Transition: \(deviceStatus.lastSuccessfulNetworkTransition)

        ## Expression
        - Mood: \(deviceStatus.expressionMood)
        - Energy: \(deviceStatus.expressionEnergy)
        - Attention: \(deviceStatus.expressionAttention)
        - Stress: \(deviceStatus.expressionStress)
        - Accessory: \(deviceStatus.expressionAccessory)
        - Motion: \(deviceStatus.expressionMotion)
        - Reason: \(deviceStatus.expressionReason)
        - Source: \(deviceStatus.expressionSource)
        - Priority: \(deviceStatus.expressionPriority)
        - Transition: \(deviceStatus.expressionTransition)
        - Last Clear: \(deviceStatus.expressionLastClearReason)
        - Age: \(deviceStatus.expressionAgeMs) ms
        - TTL Remaining: \(deviceStatus.expressionTtlRemainingMs) ms
        - Expired: \(deviceStatus.expressionExpired)

        ## OTA
        - FW Version: \(otaStatus.fwVersion)
        - Supported: \(otaStatus.otaSupported)
        - Security: \(otaStatus.securityLevel)
        - Last Result: \(otaStatus.lastOTAResult)
        - Last Error: \(otaStatus.lastOTAError)

        ## Mac Ecosystem
        - App: \(macContext.app)
        - Window: \(macContext.windowTitle)
        - Health: \(macContext.ecosystemHealth.summary)
        - Current Mac IP Hint: \(currentMacIPHint)

        ## Daily Summary
        \(dailyBehaviorSummary())
        """
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(summary, forType: .string)
        log("Device status copied", category: .device, level: .success)
    }

    func exportDiagnostics() async {
        await refreshPerformance()
        await refreshDeviceStatus()
        if diagnosticReport.items.isEmpty {
            diagnosticReport = await DiagnosticService(nodeRedURL: nodeRedURL).run(deviceStatus: deviceStatus)
        }
        do {
            let url = try DiagnosticExportService().export(
                deviceStatus: deviceStatus,
                diagnosticReport: diagnosticReport,
                appLogs: logs,
                telegramLogs: telegramLogs,
                performance: performance,
                macContext: macContext,
                companionState: companionState,
                companionTimeline: companionTimeline,
                displayEvents: displayEvents,
                otaStatus: otaStatus,
                automationRules: automationRuleSummary(),
                currentMacIPHint: currentMacIPHint,
                autoSceneEnabled: displayAutomationEnabled,
                quietUntil: automationPausedUntil,
                ecosystemHealth: macContext.ecosystemHealth,
                companionPolicy: companionPolicySnapshot(),
                suppressionSummary: suppressionSummary(),
                lastManualActionAt: lastManualActionAt,
                latestSuppressionReason: latestSuppressionReason,
                appVersion: appVersion,
                dailyHealthSummary: dailyHealthSummaryDictionary(),
                expressionDailyHealthSummary: expressionDailyHealthSummaryDictionary(),
                expressionHealthEvents: expressionHealthEvents,
                onboardingPhase: onboardingPhase,
                onboardingMessage: onboardingMessage,
                portalStatus: portalStatus,
                networkTransitionEvents: networkTransitionEvents,
                bleStatus: bleProvisioningService.status,
                wifiProfiles: bleProvisioningService.profiles,
                nearbyNetworks: bleProvisioningService.networks
            )
            log("Diagnostic package exported", detail: url.path, category: .diagnostics, level: .success)
        } catch {
            log("Diagnostic export failed", detail: error.localizedDescription, category: .diagnostics, level: .error)
        }
    }

    func sendTestExpression(_ name: String) async {
        let text = "Expression\n\(name.uppercased())\nMac-ESP32"
        enqueueDisplayText(text, style: .bubble, durationMs: 6000, source: .console)
    }

    func sendExpressionPreset(
        title: String,
        mode: String,
        mood: String,
        energy: Int,
        attention: Int,
        stress: Int,
        accessory: String,
        motion: String,
        reason: String,
        ttlMs: Int = 60_000,
        priority: Int = 80
    ) async {
        do {
            try await NodeRedClient(baseURL: nodeRedURL).sendExpressionHint(
                mode: mode,
                mood: mood,
                energy: energy,
                attention: attention,
                stress: stress,
                accessory: accessory,
                motion: motion,
                reason: reason,
                ttlMs: ttlMs,
                priority: priority,
                source: "manual_test"
            )
            log("Expression hint sent", detail: "\(title): \(mood)/\(accessory)/\(motion)", category: .device, level: .success)
            recordTimeline(source: .user, kind: .manualAction, mode: CompanionMode(rawValue: mode) ?? .normal, title: "Expression: \(title)", detail: reason, severity: .success)
            let eventExpression = ExpressionState(mood: mood, energy: energy, attention: attention, stress: stress, social: "user_active", accessory: accessory, motion: motion, reason: reason, ttlMs: ttlMs, source: "manual_test", priority: priority)
            recordExpressionEvent(.applied, mode: CompanionMode(rawValue: mode) ?? .normal, expression: eventExpression, source: "manual_test", reason: reason)
            try? await Task.sleep(nanoseconds: 600_000_000)
            await refreshDeviceStatus()
        } catch {
            log("Expression hint failed", detail: error.localizedDescription, category: .device, level: .error)
            recordTimeline(source: .user, kind: .deviceAction, mode: companionState.mode, title: "Expression 发送失败", detail: error.localizedDescription, severity: .error)
        }
    }

    func clearExpression() async {
        do {
            try await NodeRedClient(baseURL: nodeRedURL).clearExpression(source: "manual_test")
            log("Expression hint cleared", category: .device, level: .success)
            recordTimeline(source: .user, kind: .manualAction, mode: .normal, title: "清除 Expression", detail: "回到普通 face", severity: .success)
            recordExpressionEvent(.cleared, mode: .normal, expression: companionState.expression, source: "manual_test", reason: "回到普通 face", clearReason: "manual_clear")
            try? await Task.sleep(nanoseconds: 600_000_000)
            await refreshDeviceStatus()
        } catch {
            log("Clear expression failed", detail: error.localizedDescription, category: .device, level: .error)
        }
    }

    func setCompanionMode(_ mode: CompanionMode?) async {
        manualCompanionMode = mode
        let effective = mode ?? .normal
        updateCompanionState(mode: effective, reason: mode == nil ? "回到自动日常模式" : "用户手动进入 \(effective.title)")
        recordTimeline(source: .user, kind: .manualAction, mode: effective, title: "模式切换", detail: companionState.lastDecisionReason, severity: .success)
        try? await NodeRedClient(baseURL: nodeRedURL).sendModeHint(mode: effective, expression: companionState.expression, source: "app")
        if let preset = ScenePresetLibrary.presets.first(where: { $0.id == effective.defaultScene }) {
            await sendScenePreset(preset, source: "companion_mode", reason: companionState.lastDecisionReason)
        }
    }

    func sendMetricDashboardWidget() async {
        await showPerformanceOnOLED()
    }

    func showAppContextCard() async {
        let image = OLEDWidgetRenderer.renderAppContextCard(app: macContext.app, windowTitle: macContext.windowTitle)
        bitmap = image
        await sendBitmapToOLED(image, durationMs: 7000, source: "mac_context", logPrefix: "App context")
        displayEvents.insert(.init(rule: "manual", scene: .coding, reason: "app context"), at: 0)
        recordTimeline(source: .user, kind: .manualAction, mode: .coding, title: "显示 App 卡片", detail: macContext.app, severity: .info)
    }

    func showMusicCard() async {
        let playing = macContext.nowPlaying ?? NowPlayingSnapshot(title: "No track", artist: "Music", album: nil, isPlaying: false, sourceApp: "Music", duration: nil, position: nil, progress: nil)
        let image = OLEDWidgetRenderer.renderNowPlaying(title: playing.title, artist: playing.artist, progress: playing.progress)
        bitmap = image
        await sendBitmapToOLED(image, durationMs: 7000, source: "mac_context", logPrefix: "Now Playing")
        displayEvents.insert(.init(rule: "manual", scene: .music, reason: playing.title), at: 0)
        recordTimeline(source: .user, kind: .manualAction, mode: .music, title: "显示音乐卡片", detail: playing.title, severity: .info)
    }

    func showCalendarCard() async {
        let event = macContext.nextEvent ?? CalendarEventSnapshot(title: "No upcoming event", time: "--", minutesLeft: nil, calendarName: nil, permissionWarning: nil)
        let image = OLEDWidgetRenderer.renderCalendarNext(title: event.title, time: event.time, minutesLeft: event.minutesLeft)
        bitmap = image
        await sendBitmapToOLED(image, durationMs: 7000, source: "mac_context", logPrefix: "Calendar")
        displayEvents.insert(.init(rule: "manual", scene: .calendar, reason: event.title), at: 0)
        recordTimeline(source: .user, kind: .manualAction, mode: .calendar, title: "显示日程卡片", detail: event.title, severity: .info)
    }

    func showFocusTimerWidget() async {
        let image = OLEDWidgetRenderer.renderFocusTimer(minutesLeft: 25, app: macContext.app, cpu: performance.cpuPct, temp: performance.tempC)
        await sendManualWidget(image, title: "Focus Timer", mode: .focus, detail: "25 分钟专注卡片")
    }

    func showReminderWidget() async {
        let image = OLEDWidgetRenderer.renderReminderCard(items: ["保存当前工作", "检查日程", "提醒事项接入待完成"])
        await sendManualWidget(image, title: "Reminder Card", mode: .calendar, detail: "提醒事项接入待完成，当前为测试数据")
    }

    func showTelegramToastWidget() async {
        let image = OLEDWidgetRenderer.renderTelegramToast(sender: "Telegram", text: "远程消息预览")
        await sendManualWidget(image, title: "Telegram Toast", mode: .normal, detail: "Telegram 通知小组件测试")
    }

    func showSystemAlertWidget() async {
        let tempText = performance.tempC.map { "CPU \($0)C" } ?? "温度未知"
        let image = OLEDWidgetRenderer.renderSystemAlert(title: "系统提醒", detail: "\(tempText) / 我帮你盯着")
        await sendManualWidget(image, title: "System Alert", mode: .diagnostics, detail: tempText)
    }

    func showBuildStatusWidget() async {
        let image = OLEDWidgetRenderer.renderBuildStatus(status: "running", project: "Mac-ESP32", progress: 0.72)
        await sendManualWidget(image, title: "Build Status", mode: .coding, detail: "构建状态测试卡片")
    }

    private func sendManualWidget(_ image: OLEDBitmap, title: String, mode: CompanionMode, detail: String) async {
        bitmap = image
        await sendBitmapToOLED(image, durationMs: 7000, source: "manual_widget", logPrefix: title)
        displayEvents.insert(.init(rule: "manual_widget", scene: mode.defaultScene, reason: detail), at: 0)
        displayEvents = Array(displayEvents.prefix(40))
        recordTimeline(source: .user, kind: .manualAction, mode: mode, title: title, detail: detail, severity: .success)
    }

    func sendScenePreset(_ preset: DisplayScenePreset) async {
        await sendScenePreset(preset, source: "manual", reason: preset.preview)
    }

    func sendScenePreset(_ preset: DisplayScenePreset, source: String, reason: String) async {
        let image: OLEDBitmap
        switch preset.id {
        case .coding:
            image = OLEDWidgetRenderer.renderMetricDashboard(cpu: performance.cpuPct, mem: performance.memPct, temp: performance.tempC, fan: deviceStatus.fanPct, app: macContext.app)
        case .music:
            let playing = macContext.nowPlaying ?? NowPlayingSnapshot(title: "No track", artist: "Apple Music", album: nil, isPlaying: false, sourceApp: "Music", duration: nil, position: nil, progress: nil)
            image = OLEDWidgetRenderer.renderNowPlaying(title: playing.title, artist: playing.artist, progress: playing.progress)
        case .calendar:
            let event = macContext.nextEvent ?? CalendarEventSnapshot(title: "Calendar ready", time: "No access", minutesLeft: nil, calendarName: nil, permissionWarning: nil)
            image = OLEDWidgetRenderer.renderCalendarNext(title: event.title, time: event.time, minutesLeft: event.minutesLeft)
        case .night:
            image = OLEDWidgetRenderer.renderDreamcoreText(["夜深了", "屏幕轻一点", "我还醒着"])
        case .dreamcore:
            image = OLEDWidgetRenderer.renderDreamcoreText(["旧窗口在发光", "风从像素里来", "别忘了保存"])
        case .diagnostics:
            image = OLEDWidgetRenderer.renderNetworkError(reason: deviceStatus.networkReason, detail: deviceStatus.ip)
        case .ota:
            image = OLEDWidgetRenderer.renderOTAProgress(percent: 42, phase: "testing")
        case .networkError:
            image = OLEDWidgetRenderer.renderNetworkError(reason: "mqtt_failed", detail: macMqttHost)
        case .dashboard:
            image = OLEDWidgetRenderer.renderMetricDashboard(cpu: performance.cpuPct, mem: performance.memPct, temp: performance.tempC, fan: deviceStatus.fanPct, app: performance.app)
        }
        bitmap = image
        await sendBitmapToOLED(image, durationMs: preset.durationMs, source: source, logPrefix: preset.title)
        displayEvents.insert(.init(rule: source, scene: preset.id, reason: reason), at: 0)
        displayEvents = Array(displayEvents.prefix(40))
        recordTimeline(source: source == "manual" ? .user : .automation, kind: source == "manual" ? .manualAction : .automationDecision, mode: companionState.mode, title: preset.title, detail: reason, severity: .success)
    }

    func evaluateDisplayAutomationNow() async {
        await evaluateCompanionAutomation(force: true)
    }

    func pauseDisplayAutomation30Minutes() {
        automationPausedUntil = Date().addingTimeInterval(30 * 60)
        log("Display automation paused for 30 minutes", category: .companion, level: .warning)
        recordTimeline(source: .user, kind: .manualAction, mode: companionState.mode, title: "暂停自动场景", detail: "30 分钟", severity: .warning)
    }

    func setDisplayAutomation(_ enabled: Bool) {
        displayAutomationEnabled = enabled
        recordTimeline(source: .user, kind: .manualAction, mode: companionState.mode, title: enabled ? "开启自动场景" : "关闭自动场景", detail: "用户操作", severity: .info)
    }

    private func evaluateCompanionAutomation(force: Bool = false) async {
        if let manual = manualCompanionMode, !force {
            updateCompanionState(mode: manual, reason: "手动模式保持中")
            return
        }
        let policy = CompanionPolicy(
            autoEnabled: displayAutomationEnabled,
            lastManualActionAt: lastManualActionAt,
            pausedUntil: automationPausedUntil,
            enabledRules: enabledAutomationRules()
        )
        let decision = companionOrchestrator.decide(
            performance: performance,
            context: macContext,
            device: deviceStatus,
            isOTAWorking: isOTAWorking,
            policy: policy,
            force: force
        )
        await applyCompanionDecision(decision, source: force ? .user : .automation)
    }

    private func enabledAutomationRules() -> Set<String> {
        var rules = Set<String>()
        if automationCodingEnabled { rules.insert("coding") }
        if automationMusicEnabled { rules.insert("music") }
        if automationCalendarEnabled { rules.insert("calendar") }
        if automationNightEnabled { rules.insert("night") }
        if automationNetworkEnabled { rules.insert("network") }
        return rules
    }

    private func applyCompanionDecision(_ decision: CompanionDecision, source: CompanionEventSource) async {
        for event in companionOrchestrator.consumeSuppressionEvents() {
            latestSuppressionReason = event.detail
            companionState.lastExpressionSuppressed = "\(event.title)：\(event.detail)"
            log(event.title, detail: event.detail, category: .companion, level: event.severity == .warning || event.severity == .error ? .warning : .info)
            companionTimeline.insert(event, at: 0)
            let type: ExpressionHealthEventType = event.title.lowercased().contains("skipped") || event.detail.lowercased().contains("no active playback") ? .skipped : .suppressed
            recordExpressionEvent(
                type,
                mode: event.mode,
                mood: companionState.expression.mood,
                accessory: companionState.expression.accessory,
                motion: companionState.expression.motion,
                personality: deviceStatus.expressionPersonality,
                priority: event.mode?.priority ?? companionState.lastExpressionPriority,
                source: event.source.rawValue,
                reason: event.detail,
                suppressedBy: type == .suppressed ? event.title : "",
                skippedReason: type == .skipped ? event.detail : ""
            )
        }
        companionTimeline = Array(companionTimeline.prefix(120))
        switch decision {
        case .showScene(let preset, let reason, let mode):
            guard !isSending && !isDeepSeekRunning else {
                recordTimeline(source: source, kind: .automationSuppressed, mode: mode, title: "自动场景被延后", detail: "手动显示或 AI 正在使用屏幕", severity: .warning)
                recordExpressionEvent(.suppressed, mode: mode, expression: companionState.expression, source: source.rawValue, reason: "手动显示或 AI 正在使用屏幕", suppressedBy: "display_busy")
                return
            }
            updateCompanionState(mode: mode, reason: reason)
            recordExpressionApplied(mode: mode, reason: reason, source: source)
            try? await NodeRedClient(baseURL: nodeRedURL).sendModeHint(mode: mode, expression: companionState.expression, source: source.rawValue)
            await sendScenePreset(preset, source: source.rawValue, reason: reason)
        case .showWidget(let widget, let reason, let mode):
            guard !isSending && !isDeepSeekRunning else {
                recordTimeline(source: source, kind: .automationSuppressed, mode: mode, title: "自动小组件被延后", detail: "手动显示或 AI 正在使用屏幕", severity: .warning)
                recordExpressionEvent(.suppressed, mode: mode, expression: companionState.expression, source: source.rawValue, reason: "手动显示或 AI 正在使用屏幕", suppressedBy: "display_busy")
                return
            }
            updateCompanionState(mode: mode, reason: reason)
            recordExpressionApplied(mode: mode, reason: reason, source: source)
            try? await NodeRedClient(baseURL: nodeRedURL).sendModeHint(mode: mode, expression: companionState.expression, source: source.rawValue)
            let image = renderCompanionWidget(widget)
            bitmap = image
            await sendBitmapToOLED(image, durationMs: mode == .thermalAlert ? 9000 : 7000, source: source.rawValue, logPrefix: mode.title)
            displayEvents.insert(.init(rule: source.rawValue, scene: mode.defaultScene, reason: reason), at: 0)
            recordTimeline(source: source, kind: .automationDecision, mode: mode, title: mode.title, detail: reason, severity: mode == .thermalAlert ? .warning : .success)
        case .setMood(_, let reason, let mode):
            updateCompanionState(mode: mode, reason: reason)
            recordExpressionApplied(mode: mode, reason: reason, source: source)
            recordTimeline(source: source, kind: .automationDecision, mode: mode, title: "情绪更新", detail: reason, severity: .info)
        case .wakeScreen(let reason, let mode):
            updateCompanionState(mode: mode, reason: reason)
            await wakeDevice()
        case .screenOff(let reason, let mode):
            updateCompanionState(mode: mode, reason: reason)
            await screenOffDevice()
        case .notifyApp(let message):
            log(message, category: .companion)
            recordTimeline(source: source, kind: .automationDecision, mode: companionState.mode, title: "App 提示", detail: message, severity: .info)
        case .notifyTelegram(let message):
            recordTimeline(source: source, kind: .automationDecision, mode: companionState.mode, title: "Telegram 回复", detail: message, severity: .info)
        case .doNothing(let reason):
            updateCompanionState(mode: companionState.mode, reason: reason)
            if source == .user {
                recordTimeline(source: source, kind: .automationSuppressed, mode: companionState.mode, title: "没有触发场景", detail: reason, severity: .info)
                recordExpressionEvent(.skipped, mode: companionState.mode, expression: companionState.expression, source: source.rawValue, reason: reason, skippedReason: reason)
            }
        }
    }

    private func renderCompanionWidget(_ widget: CompanionWidget) -> OLEDBitmap {
        switch widget {
        case .thermalAlert(let temp):
            return OLEDWidgetRenderer.renderSystemAlert(title: "温度偏高", detail: "CPU \(temp)C / 我帮你盯着")
        case .focusTimer:
            return OLEDWidgetRenderer.renderFocusTimer(minutesLeft: 25, app: macContext.app, cpu: performance.cpuPct, temp: performance.tempC)
        case .systemAlert(let title, let detail):
            return OLEDWidgetRenderer.renderSystemAlert(title: title, detail: detail)
        }
    }

    private func updateCompanionState(mode: CompanionMode, reason: String) {
        companionState.mode = mode
        let previous = companionState.expression
        companionState.expression = ExpressionState.from(mode: mode, performance: performance, device: deviceStatus, reason: reason)
        companionState.lastDecisionTitle = mode.title
        companionState.lastDecisionReason = reason
        companionState.lastExpressionPriority = companionState.expression.priority
        companionState.lastExpressionTransition = "\(previous.mood)/\(previous.accessory) -> \(companionState.expression.mood)/\(companionState.expression.accessory)"
        if deviceStatus.networkReason != "ok", deviceStatus.networkReason != "--" {
            companionState.lastError = CompanionCopy.network(deviceStatus.networkReason)
        } else if companionState.lastError.contains("MQTT") ||
                    companionState.lastError.contains("Wi-Fi") ||
                    companionState.lastError.contains("Mac") ||
                    companionState.lastError.contains("网络") {
            companionState.lastError = ""
        }
    }

    private func recordExpressionApplied(mode: CompanionMode, reason: String, source: CompanionEventSource) {
        let expression = companionState.expression
        companionState.lastExpressionApplied = "\(expression.mood)/\(expression.accessory)/\(expression.motion)"
        companionState.lastExpressionPriority = expression.priority
        log("Expression applied", detail: "\(expression.mood) \(expression.accessory) \(expression.motion) / \(reason)", category: .companion, level: .success)
        recordTimeline(source: source, kind: .automationDecision, mode: mode, title: "Expression applied", detail: "\(expression.mood)/\(expression.accessory)/\(expression.motion)：\(reason)", severity: mode == .thermalAlert || mode == .networkError ? .warning : .info)
        recordExpressionEvent(.applied, mode: mode, expression: expression, source: source.rawValue, reason: reason)
    }

    func recordExpressionSkipped(mode: CompanionMode, reason: String, source: CompanionEventSource = .user) {
        recordTimeline(source: source, kind: .automationSuppressed, mode: mode, title: "Expression skipped", detail: reason, severity: .info)
        recordExpressionEvent(.skipped, mode: mode, expression: companionState.expression, source: source.rawValue, reason: reason, skippedReason: reason)
    }

    private func recordExpressionEvent(
        _ type: ExpressionHealthEventType,
        mode: CompanionMode?,
        expression: ExpressionState,
        source: String,
        reason: String,
        suppressedBy: String = "",
        skippedReason: String = "",
        clearReason: String = ""
    ) {
        recordExpressionEvent(
            type,
            mode: mode,
            mood: expression.mood,
            accessory: expression.accessory,
            motion: expression.motion,
            personality: expressionPersonality(for: expression),
            priority: expression.priority,
            source: source,
            reason: reason,
            ttlMs: expression.ttlMs,
            suppressedBy: suppressedBy,
            skippedReason: skippedReason,
            clearReason: clearReason
        )
    }

    private func recordExpressionEvent(
        _ type: ExpressionHealthEventType,
        mode: CompanionMode?,
        mood: String,
        accessory: String,
        motion: String,
        personality: String,
        priority: Int,
        source: String,
        reason: String,
        ttlMs: Int = 0,
        suppressedBy: String = "",
        skippedReason: String = "",
        clearReason: String = ""
    ) {
        expressionHealthEvents.insert(.init(
            eventType: type,
            mode: mode,
            mood: mood,
            accessory: accessory,
            motion: motion,
            personality: personality,
            priority: priority,
            source: source,
            reason: reason,
            ttlMs: ttlMs,
            suppressedBy: suppressedBy,
            skippedReason: skippedReason,
            clearReason: clearReason
        ), at: 0)
        expressionHealthEvents = Array(expressionHealthEvents.prefix(500))
    }

    private func expressionPersonality(for expression: ExpressionState) -> String {
        switch expression.accessory {
        case "code": return "coding_focus"
        case "music": return "music_calm"
        case "moon": return "night_sleepy"
        case "wifi": return "network_alert"
        case "heat": return "thermal_watch"
        case "ota": return "ota_thinking"
        case "calendar": return "calendar_quiet"
        default:
            return expression.motion == "breathe" ? "idle_calm" : "base_face"
        }
    }

    func recordTimeline(source: CompanionEventSource, kind: CompanionEventKind = .automationDecision, mode: CompanionMode?, title: String, detail: String, severity: CompanionSeverity) {
        if kind == .manualAction || kind == .telegramCommand || kind == .shortcutCommand || kind == .deviceAction {
            lastManualActionAt = Date()
        }
        if kind == .automationSuppressed || kind == .quietSuppressed {
            latestSuppressionReason = detail
        }
        companionTimeline.insert(.init(source: source, kind: kind, mode: mode, title: title, detail: detail, severity: severity), at: 0)
        companionTimeline = Array(companionTimeline.prefix(120))
    }

    func filteredTimeline() -> [CompanionTimelineEvent] {
        switch timelineFilter {
        case .all: return companionTimeline
        case .error: return companionTimeline.filter { $0.severity == .error }
        case .automation: return companionTimeline.filter { $0.source == .automation }
        case .device: return companionTimeline.filter { $0.source == .device }
        case .network: return companionTimeline.filter { $0.source == .network }
        case .telegram: return companionTimeline.filter { $0.source == .telegram }
        case .shortcuts: return companionTimeline.filter { $0.source == .shortcuts }
        case .ota: return companionTimeline.filter { $0.source == .ota }
        case .permission: return companionTimeline.filter { $0.source == .permission }
        }
    }

    func homeStatusMessage() -> String {
        if !deviceStatus.online { return "ESP32 离线，需要修复连接。" }
        if deviceStatus.networkReason != "ok", deviceStatus.networkReason != "--" {
            return CompanionCopy.network(deviceStatus.networkReason)
        }
        if !macContext.ecosystemHealth.isHealthy {
            return "桌面机器人可用，但 Mac 生态权限有提示。"
        }
        if !isTelegramConfiguredSafely {
            return "桌面机器人运行正常。Telegram 还未完成安全绑定。"
        }
        if otaStatus.securityLevel == "open_lan_alpha" || otaStatus.securityLevel == "not_checked" {
            return "桌面机器人运行正常。建议检查 OTA Token。"
        }
        return "桌面机器人运行正常。"
    }

    func nextStepSuggestion() -> String {
        if !deviceStatus.online { return "去“设备与配网”页使用“更换 Wi-Fi / 恢复连接”，App 会自动选择在线或 Setup AP 路径。" }
        if !currentMacIPHint.isEmpty, currentMacIPHint != macMqttHost { return "检测到 Mac IP 可能变化；换网流程会在目标 Wi-Fi 中重新检测并验证。" }
        if deviceStatus.networkReason == "mqtt_failed" { return "MQTT 连不上 Mac，建议检查 Mosquitto、Node-RED 和 MQTT_HOST。" }
        if deviceStatus.networkReason == "mac_stale" { return "Mac 状态心跳过期，建议检查 Node-RED flow 和 macbrain_status 脚本。" }
        if macContext.ecosystemHealth.calendar == .denied || macContext.ecosystemHealth.calendar == .restricted { return "日历未授权。去系统设置授权 Calendar，或忽略日程功能。" }
        if macContext.ecosystemHealth.windowTitle == .needsAccessibilityPermission || macContext.ecosystemHealth.windowTitle == .appleScriptDenied { return "窗口标题受限。去系统设置允许辅助功能/自动化权限。" }
        if !isTelegramConfiguredSafely { return "Telegram 未绑定 chat_id。去 Telegram 设置填入允许的 chat_id。" }
        if otaStatus.securityLevel == "open_lan_alpha" || otaStatus.securityLevel == "not_checked" { return "建议在“设备与 OTA”里查询 OTA 状态并设置 OTA Token。" }
        if deviceStatus.configPortal == "true" { return "配置热点仍开启。确认配网完成后关闭 Setup AP。" }
        return "无需操作。保持 App、Node-RED、MQTT 和 ESP32 常驻即可。"
    }

    func musicBehaviorExplanation() -> String {
        if let playing = macContext.nowPlaying, playing.isPlaying {
            return "Now Playing：\(playing.sourceApp) 正在播放 \(playing.title)。若未切 Music，查看 Suppressed 原因。"
        }
        let app = macContext.app.lowercased()
        if app.contains("music") {
            return "Apple Music is open but no active playback was detected."
        }
        if app.contains("spotify") {
            return "Spotify is open but no active playback was detected."
        }
        if macContext.ecosystemHealth.appleMusic == .paused {
            return "Apple Music 已打开但未播放，不触发 Music expression。"
        }
        if macContext.ecosystemHealth.spotify == .paused {
            return "Spotify 已打开但未播放，不触发 Music expression。"
        }
        if macContext.ecosystemHealth.appleMusic == .permissionDenied || macContext.ecosystemHealth.spotify == .permissionDenied {
            return "音乐状态读取被 macOS 权限拒绝。"
        }
        if macContext.ecosystemHealth.appleMusic == .error || macContext.ecosystemHealth.spotify == .error {
            return "音乐状态暂时不可读。"
        }
        return "当前没有 active playback，Music expression 不会自动触发。"
    }

    func expressionHumanSummary() -> String {
        let mood = deviceStatus.expressionMood == "--" ? companionState.expression.mood : deviceStatus.expressionMood
        let accessory = deviceStatus.expressionAccessory == "--" ? companionState.expression.accessory : deviceStatus.expressionAccessory
        let motion = deviceStatus.expressionMotion == "--" ? companionState.expression.motion : deviceStatus.expressionMotion
        let reason = deviceStatus.expressionReason == "--" ? companionState.lastDecisionReason : deviceStatus.expressionReason
        let source = deviceStatus.expressionSource == "--" ? companionState.expression.source : deviceStatus.expressionSource
        let ttl = deviceStatus.expressionTtlRemainingLabel
        return "当前表情：\(mood) / \(accessory) / \(motion)。来源：\(source)。原因：\(reason)。TTL：\(ttl)。"
    }

    var isTelegramConfiguredSafely: Bool {
        let allowed = telegramAllowedChatId.trimmingCharacters(in: .whitespacesAndNewlines)
        return !telegramToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && (!allowed.isEmpty || telegramAllowAllChatsForTesting)
    }

    func latestWarningOrError() -> String {
        if let event = companionTimeline.first(where: { $0.severity == .error || $0.severity == .warning }) {
            return "\(event.title)：\(event.detail)"
        }
        return "none"
    }

    func dailyBehaviorSummary() -> String {
        let summary = dailyHealthSummaryDictionary()
        let errors = summary["errors"] as? Int ?? 0
        let network = summary["network_changes"] as? Int ?? 0
        if errors == 0 && network <= 1 {
            return "过去 1 小时运行稳定，自动场景 \(summary["automation_decisions"] ?? 0) 次，抑制 \(summary["automation_suppressions"] ?? 0) 次，错误 0 次。"
        }
        if network > 1 {
            return "过去 1 小时出现 \(network) 次网络变化，建议检查 MQTT host。错误 \(errors) 次。"
        }
        return "过去 1 小时：自动场景 \(summary["automation_decisions"] ?? 0) 次，抑制 \(summary["automation_suppressions"] ?? 0) 次，错误 \(errors) 次。"
    }

    func expressionDailyHealthText() -> String {
        let summary = expressionDailyHealthSummaryDictionary()
        let applied = summary["expression_applied"] as? Int ?? 0
        let suppressed = summary["expression_suppressed"] as? Int ?? 0
        let skipped = summary["expression_skipped"] as? Int ?? 0
        let errors = summary["expression_errors"] as? Int ?? 0
        if errors == 0 {
            return "过去 1 小时表情运行稳定：应用 \(applied) 次，抑制 \(suppressed) 次，跳过 \(skipped) 次，错误 0 次。"
        }
        return "过去 1 小时表情有 \(errors) 次错误：应用 \(applied) 次，抑制 \(suppressed) 次，跳过 \(skipped) 次。"
    }

    func dailyHealthSummaryDictionary() -> [String: Any] {
        let cutoff = Date().addingTimeInterval(-3600)
        let events = companionTimeline.filter { $0.date >= cutoff }
        let auto = events.filter { $0.kind == .automationDecision }.count
        let suppressed = events.filter { $0.kind == .automationSuppressed || $0.kind == .quietSuppressed }.count
        let errors = events.filter { $0.severity == .error }.count
        let oled = displayEvents.filter { $0.date >= cutoff }.count
        let telegram = events.filter { $0.source == .telegram }.count
        let shortcuts = events.filter { $0.source == .shortcuts }.count
        let network = events.filter { $0.source == .network }.count
        let permission = events.filter { $0.source == .permission && ($0.severity == .warning || $0.severity == .error) }.count
        return [
            "window_sec": 3600,
            "automation_decisions": auto,
            "automation_suppressions": suppressed,
            "errors": errors,
            "oled_displays": oled,
            "telegram_commands": telegram,
            "shortcuts_actions": shortcuts,
            "network_changes": network,
            "permission_warnings": permission,
            "last_device_refresh": deviceStatus.updatedAt.description,
            "last_mac_context_refresh": macContext.updatedAt.description
        ]
    }

    func expressionDailyHealthSummaryDictionary() -> [String: Any] {
        let cutoff = Date().addingTimeInterval(-3600)
        var applied = 0
        var suppressed = 0
        var skipped = 0
        var cleared = 0
        var coding = 0
        var music = 0
        var night = 0
        var manual = 0
        var errors = 0
        var reconnectCleanup = 0
        var latestSuppressedReason = "none"
        var latestSkippedReason = "none"
        var latestClearReason = deviceStatus.expressionLastClearReason
        var latestAppliedReason = companionState.lastExpressionApplied
        var network = 0
        var thermal = 0
        var ota = 0
        var idle = 0
        var calendar = 0
        var ttlTotal = 0
        var ttlCount = 0

        for event in expressionHealthEvents where event.timestamp >= cutoff {
            switch event.eventType {
            case .applied, .replaced:
                applied += 1
                if latestAppliedReason == companionState.lastExpressionApplied {
                    latestAppliedReason = "\(event.mood)/\(event.accessory)/\(event.motion)：\(event.reason)"
                }
                if event.ttlMs > 0 {
                    ttlTotal += event.ttlMs
                    ttlCount += 1
                }
            case .suppressed:
                suppressed += 1
                if latestSuppressedReason == "none" {
                    latestSuppressedReason = event.suppressedBy.isEmpty ? event.reason : "\(event.suppressedBy)：\(event.reason)"
                }
            case .skipped:
                skipped += 1
                if latestSkippedReason == "none" {
                    latestSkippedReason = event.skippedReason.isEmpty ? event.reason : event.skippedReason
                }
            case .cleared, .expired:
                cleared += 1
                if latestClearReason == deviceStatus.expressionLastClearReason {
                    latestClearReason = event.clearReason.isEmpty ? event.reason : event.clearReason
                }
            }

            switch event.personality {
            case "coding_focus": coding += 1
            case "music_calm": music += 1
            case "night_sleepy": night += 1
            case "network_alert": network += 1
            case "thermal_watch": thermal += 1
            case "ota_thinking": ota += 1
            case "idle_calm": idle += 1
            case "calendar_quiet": calendar += 1
            default: break
            }

            if event.source == "manual_test" || event.source == "user" {
                manual += 1
            }
            if event.reason.lowercased().contains("error") || event.reason.contains("失败") {
                errors += 1
            }
            if event.clearReason.contains("reconnect") || event.reason.contains("reconnect") {
                reconnectCleanup += 1
            }
        }

        return [
            "window_sec": 3600,
            "source": "structured_expression_events",
            "expression_applied": applied,
            "expression_suppressed": suppressed,
            "expression_skipped": skipped,
            "expression_cleared": cleared,
            "coding_expression": coding,
            "music_expression": music,
            "night_expression": night,
            "network_expression": network,
            "thermal_expression": thermal,
            "ota_expression": ota,
            "idle_expression": idle,
            "calendar_expression": calendar,
            "critical_expression": network + thermal + ota,
            "manual_expression": manual,
            "expression_errors": errors,
            "average_ttl_ms": ttlCount == 0 ? 0 : ttlTotal / ttlCount,
            "current_expression": expressionHumanSummary(),
            "current_personality": deviceStatus.expressionPersonality,
            "current_ttl_remaining": deviceStatus.expressionTtlRemainingLabel,
            "last_expression_applied": latestAppliedReason,
            "last_suppressed_reason": latestSuppressedReason,
            "last_skipped_reason": latestSkippedReason,
            "last_clear_reason": latestClearReason,
            "reconnect_cleanup_count": reconnectCleanup
        ]
    }

    func logSummary(category: AppLogCategory? = nil) -> (count: Int, warnings: Int, errors: Int, latestImportant: String) {
        let selected = logsFor(category)
        let warnings = selected.filter { $0.level == .warning }.count
        let errors = selected.filter { $0.level == .error }.count
        let important = selected.first { $0.level == .error || $0.level == .warning } ?? selected.first
        return (selected.count, warnings, errors, important?.line ?? "暂无日志")
    }

    func logsFor(_ category: AppLogCategory?) -> [AppLogEntry] {
        guard let category else { return logs }
        return logs.filter { $0.category == category }
    }

    func exportLogs(category: AppLogCategory? = nil) {
        do {
            let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
            let name = category.map { "MacESP32-\($0.rawValue)-logs-\(stamp).json" } ?? "MacESP32-all-logs-\(stamp).json"
            let url = FileManager.default.homeDirectoryForCurrentUser
                .appendingPathComponent("Desktop")
                .appendingPathComponent(name)
            let selected = logsFor(category).map(\.dictionary)
            let data = try JSONSerialization.data(withJSONObject: ["logs": selected], options: [.prettyPrinted, .sortedKeys])
            try data.write(to: url)
            log("Logs exported", detail: url.path, category: .diagnostics, level: .success)
            NSWorkspace.shared.activateFileViewerSelecting([url])
        } catch {
            log("Log export failed", detail: error.localizedDescription, category: .diagnostics, level: .error)
        }
    }

    private func observeDeviceStateChange() {
        if lastNetworkReason.isEmpty {
            lastNetworkReason = deviceStatus.networkReason
        } else if lastNetworkReason != deviceStatus.networkReason {
            let previousReason = lastNetworkReason
            recordTimeline(source: .network, kind: .networkChanged, mode: companionState.mode, title: "网络状态变化", detail: "\(previousReason) -> \(deviceStatus.networkReason)", severity: deviceStatus.networkReason == "ok" ? .success : .warning)
            lastNetworkReason = deviceStatus.networkReason
            if deviceStatus.networkReason == "ok", companionState.mode == .networkError {
                updateCompanionState(mode: .normal, reason: "网络已恢复")
                recordTimeline(source: .network, kind: .networkChanged, mode: .normal, title: "网络已恢复", detail: "network_reason = ok", severity: .success)
            }
            if previousReason != "ok", deviceStatus.networkReason == "ok" {
                recordTimeline(source: .network, kind: .deviceAction, mode: companionState.mode, title: "Expression reconnect cleanup", detail: "network recovered, clear stale expression", severity: .info)
                recordExpressionEvent(.cleared, mode: companionState.mode, expression: companionState.expression, source: "reconnect_cleanup", reason: "network recovered, clear stale expression", clearReason: "mqtt_reconnect_cleanup")
                Task { [nodeRedURL] in
                    try? await NodeRedClient(baseURL: nodeRedURL).clearExpression(source: "reconnect_cleanup")
                }
            }
        }
        if lastLockState.isEmpty {
            lastLockState = deviceStatus.lockState
        } else if lastLockState != deviceStatus.lockState {
            recordTimeline(source: .device, kind: .macContextChanged, mode: deviceStatus.macLocked ? .sleep : .normal, title: deviceStatus.macLocked ? "Mac 已锁屏" : "Mac 已解锁", detail: "mac_state.locked = \(deviceStatus.macLocked)", severity: .info)
            lastLockState = deviceStatus.lockState
        }
    }

    private func observeEcosystemHealthChange() {
        let health = macContext.ecosystemHealth
        if !hasSeenEcosystemHealth {
            hasSeenEcosystemHealth = true
            lastEcosystemHealth = health
            if health.spotify == .notInstalled {
                recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "Spotify 跳过", detail: "Spotify 未安装，已跳过检测", severity: .info)
            } else if health.spotify == .notRunning {
                recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "Spotify 跳过", detail: "Spotify 未运行，已跳过检测", severity: .info)
            }
            if health.appleMusic == .notRunning {
                recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "Apple Music 跳过", detail: "Apple Music 未运行，已跳过检测", severity: .info)
            }
            if health.calendar == .denied || health.calendar == .restricted {
                recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "日历权限", detail: "日历未授权，无法显示下一项日程", severity: .warning)
            }
            return
        }
        if health == lastEcosystemHealth { return }
        if lastEcosystemHealth.summary.isEmpty {
            lastEcosystemHealth = health
            return
        }
        if health.spotify != lastEcosystemHealth.spotify {
            recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "Spotify 状态", detail: health.spotify == .notInstalled ? "Spotify 未安装，已跳过检测" : "Spotify \(health.spotify.label)", severity: health.spotify == .error || health.spotify == .permissionDenied ? .warning : .info)
        }
        if health.appleMusic != lastEcosystemHealth.appleMusic {
            recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "Apple Music 状态", detail: health.appleMusic == .notRunning ? "Apple Music 未运行，已跳过检测" : "Apple Music \(health.appleMusic.label)", severity: health.appleMusic == .error || health.appleMusic == .permissionDenied ? .warning : .info)
        }
        if health.windowTitle != lastEcosystemHealth.windowTitle {
            recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "窗口标题权限", detail: health.windowTitle.label, severity: health.windowTitle == .normal ? .success : .warning)
        }
        if health.calendar != lastEcosystemHealth.calendar {
            recordTimeline(source: .permission, kind: .macContextChanged, mode: companionState.mode, title: "日历权限", detail: health.calendar == .denied ? "日历未授权，无法显示下一项日程" : health.calendar.label, severity: health.calendar == .authorized ? .success : .warning)
        }
        lastEcosystemHealth = health
    }

    private func automationRuleSummary() -> [[String: Any]] {
        [
            ["id": "coding", "enabled": automationCodingEnabled],
            ["id": "music", "enabled": automationMusicEnabled],
            ["id": "calendar", "enabled": automationCalendarEnabled],
            ["id": "night", "enabled": automationNightEnabled],
            ["id": "network", "enabled": automationNetworkEnabled],
            ["id": "auto", "enabled": displayAutomationEnabled]
        ]
    }

    private func companionPolicySnapshot() -> [String: Any] {
        [
            "auto_enabled": displayAutomationEnabled,
            "quiet_hours": "23:30-08:00",
            "minimum_auto_scene_interval_sec": 60,
            "manual_override_grace_sec": 30,
            "same_scene_cooldown_sec": 90,
            "same_song_cooldown_sec": 300,
            "same_window_cooldown_sec": 180,
            "night_ambient_cooldown_sec": 1200,
            "network_error_cooldown_sec": 120,
            "thermal_alert_cooldown_sec": 300,
            "paused_until": automationPausedUntil?.description ?? NSNull()
        ]
    }

    private func suppressionSummary() -> [String: Any] {
        [
            "latest_suppression_reason": latestSuppressionReason,
            "suppression_count": companionTimeline.filter { $0.kind == .automationSuppressed || $0.kind == .quietSuppressed }.count,
            "last_manual_action_age_sec": lastManualActionAgeSec.map { $0 as Any } ?? NSNull()
        ]
    }

    var lastManualActionAgeSec: Int? {
        guard let lastManualActionAt else { return nil }
        return max(0, Int(Date().timeIntervalSince(lastManualActionAt)))
    }

    func queryOTAStatus(recordTimelineEvent: Bool = true) async {
        guard deviceStatus.online else {
            otaMessage = "ESP32 离线，无法查询 OTA"
            return
        }
        isOTAWorking = true
        defer { isOTAWorking = false }
        do {
            otaStatus = try await ESP32DirectClient(host: deviceStatus.ip).fetchOTAStatus()
            otaStatusCheckedAt = Date()
            otaMessage = otaStatus.otaSupported ? "OTA 可用，安全级别：\(otaStatus.securityLevel)" : "OTA 不可用：\(otaStatus.reason)"
            log("OTA status", detail: otaMessage, category: .ota, level: otaStatus.otaSupported ? .info : .warning)
            if recordTimelineEvent {
                recordTimeline(source: .ota, kind: .otaProgress, mode: .ota, title: "OTA 状态查询", detail: otaMessage, severity: otaStatus.otaSupported ? .info : .warning)
            }
        } catch {
            otaMessage = "OTA 查询失败：\(error.localizedDescription)"
            log("OTA query failed", detail: error.localizedDescription, category: .ota, level: .error)
            if recordTimelineEvent {
                recordTimeline(source: .ota, kind: .otaFailed, mode: .ota, title: "OTA 状态查询失败", detail: error.localizedDescription, severity: .error)
            }
        }
    }

    func generateOTAToken() {
        let bytes = (0..<24).map { _ in UInt8.random(in: 0...255) }
        otaToken = Data(bytes).base64EncodedString()
        otaMessage = "已生成 OTA Token，请写入设备"
    }

    func writeOTATokenToDevice() async {
        let token = otaToken.trimmingCharacters(in: .whitespacesAndNewlines)
        guard token.count >= 8 else {
            otaMessage = "OTA Token 至少 8 个字符"
            return
        }
        guard deviceStatus.online else {
            otaMessage = "ESP32 离线，无法写入 OTA Token"
            return
        }
        isOTAWorking = true
        defer { isOTAWorking = false }
        do {
            try await NodeRedClient(baseURL: nodeRedURL).sendOTAConfig(token: token)
            otaMessage = "OTA Token 已下发，稍后重新查询状态"
            recordTimeline(source: .ota, kind: .otaProgress, mode: .ota, title: "OTA Token 已下发", detail: "设备将要求 X-OTA-Token", severity: .success)
            try? await Task.sleep(nanoseconds: 1_000_000_000)
            await queryOTAStatus()
        } catch {
            otaMessage = "OTA Token 写入失败：\(error.localizedDescription)"
            recordTimeline(source: .ota, kind: .otaFailed, mode: .ota, title: "OTA Token 写入失败", detail: error.localizedDescription, severity: .error)
        }
    }

    func chooseFirmwareFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.data]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            guard url.pathExtension.lowercased() == "bin" else {
                otaMessage = "请选择 .bin 固件文件"
                return
            }
            otaSelectedFile = url
            otaMessage = "已选择 \(url.lastPathComponent)"
        }
    }

    func uploadFirmwareOTA() async {
        guard let file = otaSelectedFile else {
            otaMessage = "请先选择 .bin 文件"
            return
        }
        guard deviceStatus.online else {
            otaMessage = "ESP32 离线，不能 OTA"
            return
        }
        isOTAWorking = true
        otaProgress = 0
        defer { isOTAWorking = false }
        do {
            let attrs = try FileManager.default.attributesOfItem(atPath: file.path)
            let size = attrs[.size] as? NSNumber
            if (size?.intValue ?? 0) <= 0 {
                otaMessage = "固件文件为空"
                return
            }
            let status = try await ESP32DirectClient(host: deviceStatus.ip).fetchOTAStatus()
            guard status.otaSupported else {
                otaMessage = "当前分区不支持 OTA：\(status.reason)"
                return
            }
            if status.tokenRequired && otaToken.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                otaMessage = "设备要求 OTA Token，请先填写或生成 Token"
                return
            }
            if let size, size.intValue > status.freeSketchSpace {
                otaMessage = "固件过大：\(size.intValue) > \(status.freeSketchSpace)"
                return
            }
            otaMessage = "正在上传 OTA（multipart，等待设备写入）..."
            recordTimeline(source: .ota, kind: .otaStarted, mode: .ota, title: "OTA 开始", detail: file.lastPathComponent, severity: .warning)
            try await ESP32DirectClient(host: deviceStatus.ip).uploadFirmware(fileURL: file, otaToken: otaToken) { [weak self] value in
                Task { @MainActor in self?.otaProgress = value }
            }
            otaMessage = "OTA 上传完成，ESP32 将重启"
            log("OTA upload complete", detail: otaMessage, category: .ota, level: .success)
            recordTimeline(source: .ota, kind: .otaSucceeded, mode: .ota, title: "OTA 上传完成", detail: file.lastPathComponent, severity: .success)
        } catch {
            otaMessage = "OTA 失败：\(error.localizedDescription)"
            log("OTA failed", detail: error.localizedDescription, category: .ota, level: .error)
            recordTimeline(source: .ota, kind: .otaFailed, mode: .ota, title: "OTA 失败", detail: error.localizedDescription, severity: .error)
        }
    }

    func log(
        _ title: String,
        detail: String = "",
        category: AppLogCategory = .app,
        level: AppLogLevel = .info,
        source: String = "app",
        mode: String? = nil,
        scene: String? = nil,
        action: String? = nil
    ) {
        logs.insert(AppLogEntry(
            category: category,
            level: level,
            title: AppLogEntry.redact(title),
            detail: AppLogEntry.redact(detail),
            source: AppLogEntry.redact(source),
            mode: mode,
            scene: scene,
            action: action
        ), at: 0)
        logs = Array(logs.prefix(1_000))
    }

    private func enqueueDisplayText(_ value: String, style: ConsoleStyle, durationMs: Int, source: DisplayQueueSource) {
        let clean = value.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !clean.isEmpty else { return }
        displayQueue.append(DisplayQueueItem(text: clean, style: style, durationMs: max(6000, durationMs), source: source))
        log("\(source.label) queued", detail: "queue \(displayQueue.count)", category: .display, source: source.rawValue)
        if source == .console || source == .telegram || source == .shortcuts {
            let timelineSource: CompanionEventSource = source == .telegram ? .telegram : (source == .shortcuts ? .shortcuts : .user)
            let kind: CompanionEventKind = source == .telegram ? .telegramCommand : (source == .shortcuts ? .shortcutCommand : .manualAction)
            let detail = clean.count > 40 ? String(clean.prefix(40)) + "..." : clean
            recordTimeline(source: timelineSource, kind: kind, mode: companionState.mode, title: "手动文字显示", detail: detail, severity: .info)
        }
        startDisplayQueue()
    }

    private func startDisplayQueue() {
        guard displayQueueTask == nil else { return }
        displayQueueTask = Task { [weak self] in
            await self?.processDisplayQueue()
        }
    }

    private func processDisplayQueue() async {
        while !Task.isCancelled {
            guard !displayQueue.isEmpty else {
                displayQueueTask = nil
                activeDisplayItem = nil
                return
            }
            let item = displayQueue.removeFirst()
            activeDisplayItem = item
            isSending = true
            await sendPagedTextToOLED(item.text, style: item.style, durationMs: item.durationMs, source: item.source.rawValue, logPrefix: item.source.label)
            isSending = false
            let pageCount = max(1, OLEDRenderer.renderPages(text: limitSentenceLength(item.text), style: item.style).count)
            let waitMs = min(max(item.durationMs * pageCount, 1200), 45_000)
            try? await Task.sleep(nanoseconds: UInt64(waitMs) * 1_000_000)
        }
    }

    private func sendDeviceAction(_ action: String, label: String, timeoutMs: Int? = nil, kind: CompanionEventKind = .deviceAction) async {
        isDeviceBusy = true
        defer { isDeviceBusy = false }
        do {
            try await NodeRedClient(baseURL: nodeRedURL).sendDeviceAction(action, timeoutMs: timeoutMs)
            log("\(label) command sent", category: .device, level: .success, action: action)
            recordTimeline(source: .device, kind: kind, mode: companionState.mode, title: label, detail: action, severity: .success)
        } catch {
            log("\(label) command failed", detail: error.localizedDescription, category: .device, level: .error, action: action)
            recordTimeline(source: .device, kind: kind, mode: companionState.mode, title: "\(label) failed", detail: error.localizedDescription, severity: .error)
        }
    }

    private func sendPagedTextToOLED(_ value: String, style: ConsoleStyle, durationMs: Int, source: String, logPrefix: String) async {
        do {
            let pages = OLEDRenderer.renderPages(text: limitSentenceLength(value), style: style)
            bitmap = pages.first ?? OLEDRenderer.render(text: "", style: style)
            if pages.count == 1 {
                try await NodeRedClient(baseURL: nodeRedURL).send(bitmap: bitmap, durationMs: max(6000, durationMs))
            } else {
                try await NodeRedClient(baseURL: nodeRedURL).sendPages(pages, durationMs: max(6000, durationMs), source: source)
            }
            log("\(logPrefix) sent to ESP32", detail: "\(pages.count) page(s)", category: .display, level: .success, source: source)
        } catch {
            log("\(logPrefix) send failed", detail: error.localizedDescription, category: .display, level: .error, source: source)
        }
    }

    private func sendBitmapToOLED(_ bitmap: OLEDBitmap, durationMs: Int, source: String, logPrefix: String) async {
        do {
            try await NodeRedClient(baseURL: nodeRedURL).send(bitmap: bitmap, durationMs: durationMs)
            log("\(logPrefix) sent to ESP32", category: .display, level: .success, source: source)
        } catch {
            log("\(logPrefix) send failed", detail: error.localizedDescription, category: .display, level: .error, source: source)
        }
    }

    private func streamAssistantToOLED(force: Bool) async {
        let now = Date()
        guard force || now.timeIntervalSince(lastStreamSend) > 0.65 else { return }
        lastStreamSend = now
        let window = displayWindow(for: liveAssistantText, maxLines: 4)
        guard !window.isEmpty else { return }
        do {
            bitmap = OLEDRenderer.render(text: window, style: .full)
            try await NodeRedClient(baseURL: nodeRedURL).send(bitmap: bitmap, durationMs: 6000)
        } catch {
            log("DeepSeek OLED stream failed", detail: error.localizedDescription, category: .display, level: .error)
        }
    }

    private func displayWindow(for value: String, maxLines: Int) -> String {
        let lines = wrapForOLED(limitSentenceLength(value))
        return lines.suffix(maxLines).joined(separator: "\n")
    }

    private func limitSentenceLength(_ value: String) -> String {
        let separators = CharacterSet(charactersIn: "。！？!?；;\n")
        var output: [String] = []
        var current = ""
        for scalar in value.unicodeScalars {
            let ch = String(scalar)
            if separators.contains(scalar) {
                if !current.isEmpty { output.append(current) }
                current = ""
            } else {
                current += ch
                if current.count >= 12 {
                    output.append(current)
                    current = ""
                }
            }
        }
        if !current.isEmpty { output.append(current) }
        return output.joined(separator: "\n")
    }

    private func wrapForOLED(_ value: String) -> [String] {
        value
            .split(separator: "\n", omittingEmptySubsequences: false)
            .flatMap { line -> [String] in
                var chunks: [String] = []
                var current = ""
                for char in line {
                    current.append(char)
                    if current.count >= 9 {
                        chunks.append(current)
                        current = ""
                    }
                }
                if !current.isEmpty || chunks.isEmpty { chunks.append(current) }
                return chunks
            }
    }

    private func oledPerformanceText(_ snapshot: MacPerformanceSnapshot) -> String {
        let temp = snapshot.tempC.map { "\($0)C" } ?? "--"
        return """
        CPU \(snapshot.cpuPct)% \(temp)
        MEM \(snapshot.memPct)%
        \(String(format: "%.1f", snapshot.memoryUsedGB))/\(String(format: "%.0f", snapshot.memoryTotalGB))GB
        SSD \(Int(storagePct(snapshot)))%
        """
    }

    private func storagePct(_ snapshot: MacPerformanceSnapshot) -> Double {
        guard snapshot.storageTotalGB > 0 else { return 0 }
        return snapshot.storageUsedGB / snapshot.storageTotalGB * 100
    }

    private func formatPerformanceForTelegram(_ snapshot: MacPerformanceSnapshot) -> String {
        let temp = snapshot.tempC.map { "\($0)C" } ?? "unknown"
        return """
        卞恺 Mac Status
        CPU: \(snapshot.cpuPct)%
        Memory: \(snapshot.memPct)% (\(String(format: "%.1f", snapshot.memoryUsedGB))/\(String(format: "%.1f", snapshot.memoryTotalGB)) GB)
        Temp: \(temp)
        Storage: \(Int(storagePct(snapshot)))% used
        App: \(snapshot.app)
        """
    }

    private func pollTelegram(token: String) async {
        let client = TelegramClient(token: token)
        var offset = UserDefaults.standard.object(forKey: "telegramLastUpdateId") as? Int
        if let saved = offset {
            offset = saved + 1
            telegramLog("Telegram resume from update_id \(saved)")
        } else {
            do {
                let pending = try await client.getUpdates(offset: nil)
                if let latest = pending.map(\.updateId).max() {
                    UserDefaults.standard.set(latest, forKey: "telegramLastUpdateId")
                    offset = latest + 1
                    telegramLog("Telegram skipped \(pending.count) old update(s)")
                }
            } catch {
                telegramLog("Telegram initial sync failed: \(error.localizedDescription)")
            }
        }
        defer {
            telegramTask = nil
            isTelegramRunning = false
            isStartingTelegram = false
        }
        while !Task.isCancelled {
            do {
                let updates = try await client.getUpdates(offset: offset)
                for update in updates {
                    offset = update.updateId + 1
                    UserDefaults.standard.set(update.updateId, forKey: "telegramLastUpdateId")
                    guard let message = update.message, let text = message.text else { continue }
                    await handleTelegram(text: text, chatId: message.chat.id, client: client)
                }
            } catch {
                telegramLog("Telegram error: \(error.localizedDescription)")
                try? await Task.sleep(nanoseconds: 4_000_000_000)
            }
        }
    }

    private func handleTelegram(text: String, chatId: Int64, client: TelegramClient) async {
        if !telegramChatAllowed(chatId) {
            telegramLog("TG blocked chat_id \(chatId)")
            recordTimeline(source: .telegram, kind: .telegramCommand, mode: companionState.mode, title: "Telegram 未授权", detail: "blocked chat_id \(chatId)", severity: .warning)
            try? await client.sendMessage(chatId: chatId, text: "未绑定 chat_id。你的 chat_id 是 \(chatId)。请在 App 的 Telegram 设置里填入它，或开启测试模式。")
            return
        }
        telegramLog("TG: \(text)")
        recordTimeline(source: .telegram, kind: .telegramCommand, mode: companionState.mode, title: "Telegram 命令", detail: text, severity: .info)
        switch TelegramCommandRouter().parse(text) {
        case .show(let body):
            enqueueDisplayText(body, style: .bubble, durationMs: durationMs, source: .telegram)
            try? await client.sendMessage(chatId: chatId, text: "已显示到 OLED")
        case .ask(let body):
            prompt = body
            await askDeepSeek()
            let reply = liveAssistantText.isEmpty ? "没有回复" : liveAssistantText
            try? await client.sendMessage(chatId: chatId, text: String(reply.prefix(900)))
        case .status:
            await refreshPerformance()
            await refreshMacContext()
            await showPerformanceOnOLED()
            try? await client.sendMessage(chatId: chatId, text: formatStatusForTelegram())
        case .device:
            await refreshDeviceStatus()
            try? await client.sendMessage(chatId: chatId, text: formatDeviceForTelegram(deviceStatus))
        case .wake:
            await handleTelegramWake(chatId: chatId, client: client)
        case .screenOff:
            await refreshDeviceStatus()
            guard deviceStatus.online else {
                try? await client.sendMessage(chatId: chatId, text: "设备离线，无法熄屏。可发送 /repair。")
                return
            }
            await screenOffDevice()
            recordTimeline(source: .telegram, kind: .telegramCommand, mode: companionState.mode, title: "Telegram 熄屏", detail: "/screen_off", severity: .success)
            try? await client.sendMessage(chatId: chatId, text: "OLED 已熄屏。")
        case .repair:
            await repairConnection()
            await refreshDeviceStatus()
            try? await client.sendMessage(chatId: chatId, text: deviceStatus.online ? "我试着修复了一下，现在设备在线。" : "我试着修复了一下，但设备仍离线。请在 App 里检查配网。")
        case .mode(let raw):
            if let raw, let mode = CompanionMode(rawValue: raw.lowercased()) {
                await setCompanionMode(mode == .normal ? nil : mode)
                try? await client.sendMessage(chatId: chatId, text: "现在是\(mode.title)模式。")
            } else {
                try? await client.sendMessage(chatId: chatId, text: "当前模式：\(companionState.mode.title)。可用：normal focus coding music calendar night")
            }
        case .scene(let raw):
            if let id = DisplaySceneID(rawValue: raw), let preset = ScenePresetLibrary.presets.first(where: { $0.id == id }) {
                await sendScenePreset(preset, source: "telegram", reason: "/scene \(raw)")
                try? await client.sendMessage(chatId: chatId, text: "已显示 \(preset.title)。")
            } else {
                try? await client.sendMessage(chatId: chatId, text: "找不到这个场景。可用：dashboard coding music calendar night dreamcore")
            }
        case .music:
            await showMusicCard()
            try? await client.sendMessage(chatId: chatId, text: "已显示当前音乐。")
        case .calendar:
            await showCalendarCard()
            try? await client.sendMessage(chatId: chatId, text: "已显示下一项日程。")
        case .quiet(let minutes):
            automationPausedUntil = Date().addingTimeInterval(TimeInterval(max(1, minutes) * 60))
            recordTimeline(source: .telegram, kind: .telegramCommand, mode: companionState.mode, title: "暂停自动场景", detail: "\(minutes) 分钟", severity: .warning)
            try? await client.sendMessage(chatId: chatId, text: "已暂停自动场景 \(minutes) 分钟，手动命令仍可使用。")
        case .auto(let enabled):
            setDisplayAutomation(enabled)
            try? await client.sendMessage(chatId: chatId, text: enabled ? "自动场景已打开。" : "自动场景已关闭。")
        case .ota:
            await queryOTAStatus()
            try? await client.sendMessage(chatId: chatId, text: "OTA：\(otaStatus.fwVersion)，\(otaStatus.securityLevel)，\(otaMessage)")
        case .help:
            try? await client.sendMessage(chatId: chatId, text: telegramHelpText)
        case .unknown:
            try? await client.sendMessage(chatId: chatId, text: telegramHelpText)
        }
    }

    private var telegramHelpText: String {
        CompanionCopy.telegramHelp()
    }

    private func handleTelegramWake(chatId: Int64, client: TelegramClient) async {
        await refreshDeviceStatus()
        guard deviceStatus.online else {
            try? await client.sendMessage(chatId: chatId, text: "设备当前离线，无法直接唤醒屏幕。可发送 /repair 或在 App 里点一键修复连接。")
            return
        }
        let wasOn = deviceStatus.screenOn == "true"
        await wakeDevice()
        await clearSceneDevice()
        enqueueDisplayText("你好\nOLED 已点亮", style: .bubble, durationMs: 6000, source: .telegram)
        recordTimeline(source: .telegram, kind: .telegramCommand, mode: companionState.mode, title: "Telegram 唤醒 OLED", detail: wasOn ? "screen already on" : "screen_on + clear_scene", severity: .success)
        try? await Task.sleep(nanoseconds: 1_000_000_000)
        await refreshDeviceStatus()
        let reply = wasOn ? "小屏幕已经亮着，我帮你刷新了一下状态。" : "已唤醒小屏幕，OLED 已点亮。"
        try? await client.sendMessage(chatId: chatId, text: reply)
    }

    private func telegramChatAllowed(_ chatId: Int64) -> Bool {
        let allowed = telegramAllowedChatId.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !allowed.isEmpty else { return telegramAllowAllChatsForTesting }
        return allowed
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .contains(String(chatId))
    }

    private func formatDeviceForTelegram(_ snapshot: DeviceStatusSnapshot) -> String {
        """
        Mac-esp32 Device
        Online: \(snapshot.online ? "yes" : "no")
        FW: \(snapshot.firmware)
        IP: \(snapshot.ip)
        RSSI: \(snapshot.rssi)
        Mood: \(snapshot.mood)
        Scene: \(snapshot.scene)
        Screen: \(snapshot.screenOn)
        Mode: \(snapshot.companionMode)
        Expression: \(snapshot.expressionMood) / \(snapshot.expressionAccessory)
        Fan: \(snapshot.fanPct)%
        Net: \(snapshot.networkReason)
        """
    }

    private func formatStatusForTelegram() -> String {
        let thermalLine = (performance.tempC ?? 0) >= 75 ? "\n提醒：温度偏高，我帮你盯着。" : ""
        return """
        当前模式：\(companionState.mode.title)
        Mac：\(performance.app)
        CPU：\(performance.cpuPct)%  MEM：\(performance.memPct)%
        温度：\(performance.tempC.map { "\($0)C" } ?? "--")
        OLED：\(deviceStatus.screenOn)  Scene：\(deviceStatus.scene)
        网络：\(CompanionCopy.network(deviceStatus.networkReason))\(thermalLine)
        """
    }

    private func telegramLog(_ message: String) {
        telegramLogs.insert(TelegramLogEntry(text: message), at: 0)
        telegramLogs = Array(telegramLogs.prefix(80))
        log(message, category: .telegram, source: "telegram")
    }

    private func savePreference(_ value: String, for key: String) {
        guard !isRestoringPreferences else { return }
        UserDefaults.standard.set(value, forKey: key)
    }

    private func savePreference(_ value: Int, for key: String) {
        guard !isRestoringPreferences else { return }
        UserDefaults.standard.set(value, forKey: key)
    }

    private func savePreference(_ value: Bool, for key: String) {
        guard !isRestoringPreferences else { return }
        UserDefaults.standard.set(value, forKey: key)
    }

    private func saveSecret(_ value: String, account: String) {
        guard !isRestoringPreferences else { return }
        KeychainStore.save(value, account: account)
    }
}
