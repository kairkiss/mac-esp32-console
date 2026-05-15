import Foundation
import Darwin

struct LocalNetworkService {
    func localIPAddresses() async -> [String] {
        await Task.detached {
            var addresses: [String] = []
            var interfaces: UnsafeMutablePointer<ifaddrs>?
            guard getifaddrs(&interfaces) == 0, let first = interfaces else { return addresses }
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
                        if !value.hasPrefix("127.") {
                            addresses.append(value)
                        }
                    }
                }
                pointer = current.pointee.ifa_next
            }
            return Array(Set(addresses)).sorted()
        }.value
    }
}
