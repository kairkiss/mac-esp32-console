import Foundation
import Darwin

struct LocalNetworkService {
    func localIPAddresses() async -> [String] {
        await localIPv4Candidates().map(\.address)
    }

    func localIPv4Candidates() async -> [LocalIPv4Candidate] {
        await Task.detached {
            var candidates: [LocalIPv4Candidate] = []
            var interfaces: UnsafeMutablePointer<ifaddrs>?
            guard getifaddrs(&interfaces) == 0, let first = interfaces else { return candidates }
            defer { freeifaddrs(interfaces) }

            var pointer: UnsafeMutablePointer<ifaddrs>? = first
            while let current = pointer {
                let flags = Int32(current.pointee.ifa_flags)
                let isUp = (flags & IFF_UP) == IFF_UP
                let isLoopback = (flags & IFF_LOOPBACK) == IFF_LOOPBACK
                if isUp, !isLoopback, let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                    var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                    let result = getnameinfo(
                        addr,
                        socklen_t(addr.pointee.sa_len),
                        &hostname,
                        socklen_t(hostname.count),
                        nil,
                        0,
                        NI_NUMERICHOST
                    )
                    if result == 0 {
                        let value = String(cString: hostname)
                        let interface = String(cString: current.pointee.ifa_name)
                        if Self.isUsable(address: value, interface: interface) {
                            candidates.append(.init(
                                interface: interface,
                                address: value,
                                priority: Self.interfacePriority(interface)
                            ))
                        }
                    }
                }
                pointer = current.pointee.ifa_next
            }
            var unique: [String: LocalIPv4Candidate] = [:]
            for candidate in candidates {
                let previous = unique[candidate.address]
                if previous == nil || candidate.priority < previous!.priority {
                    unique[candidate.address] = candidate
                }
            }
            return unique.values.sorted {
                if $0.priority != $1.priority { return $0.priority < $1.priority }
                return $0.address.localizedStandardCompare($1.address) == .orderedAscending
            }
        }.value
    }

    func stableBonjourHostname() async -> String {
        await Task.detached {
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/sbin/scutil")
            process.arguments = ["--get", "LocalHostName"]
            let output = Pipe()
            process.standardOutput = output
            process.standardError = Pipe()
            do {
                try process.run()
                process.waitUntilExit()
                if process.terminationStatus == 0 {
                    let name = String(data: output.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8)?
                        .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                    if !name.isEmpty { return "\(name).local" }
                }
            } catch {}
            return ""
        }.value
    }

    private static func isUsable(address: String, interface: String) -> Bool {
        if address.hasPrefix("127.") || address.hasPrefix("169.254.") || address.hasPrefix("192.168.4.") {
            return false
        }
        let excluded = ["lo", "utun", "awdl", "llw", "bridge", "vmnet", "vbox", "docker", "gif", "stf"]
        if excluded.contains(where: { interface.lowercased().hasPrefix($0) }) { return false }
        return address.hasPrefix("10.") || address.hasPrefix("192.168.") || isPrivate172(address)
    }

    private static func isPrivate172(_ address: String) -> Bool {
        let parts = address.split(separator: ".").compactMap { Int($0) }
        return parts.count == 4 && parts[0] == 172 && (16...31).contains(parts[1])
    }

    private static func interfacePriority(_ interface: String) -> Int {
        switch interface.lowercased() {
        case "en0": return 0
        case "en1": return 1
        default: return 10
        }
    }
}
