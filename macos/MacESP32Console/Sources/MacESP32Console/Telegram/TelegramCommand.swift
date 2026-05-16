import Foundation

enum TelegramCommand {
    case help
    case status
    case device
    case wake
    case screenOff
    case repair
    case mode(String?)
    case scene(String)
    case music
    case calendar
    case quiet(Int)
    case auto(Bool)
    case ota
    case show(String)
    case ask(String)
    case unknown
}
