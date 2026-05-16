import Foundation

enum CompanionCopy {
    static func network(_ reason: String) -> String {
        switch reason {
        case "wifi_disconnected", "wifi_failed": return "Wi-Fi 没连上"
        case "mqtt_failed": return "MQTT 连不上 Mac"
        case "mac_stale": return "Mac 暂时没心跳"
        case "node_red_failed": return "Node-RED 暂时没回应"
        default: return reason.isEmpty || reason == "--" ? "网络状态未知" : reason
        }
    }

    static let nightLines = ["夜深了", "屏幕轻一点", "记得保存"]
    static let codingLines = ["进入专注", "我帮你看状态"]
    static let otaLines = ["准备更新", "正在写入", "不要断电"]

    static func telegramHelp() -> String {
        """
        命令：
        /status /device /wake /screen_off /repair
        /mode /mode focus /mode normal
        /scene dashboard /scene music /scene calendar
        /music /calendar /quiet 30
        /auto on /auto off /ota
        /show 文字 /ask 问题
        """
    }
}
