import Foundation

/// Hosts on the family's own network. App Transport Security allows plain HTTP only to local networking
/// (`NSAllowsLocalNetworking`), so the family services Plinx connects to (Youtarr, Seerr) accept an `http` address
/// only for one of these hosts.
enum LocalNetworkAddress {
    /// `localhost`, a `.local` name, a loopback or private IPv4 address, or a unique-local or link-local IPv6 address.
    static func isLocalHost(_ host: String) -> Bool {
        let host = host.lowercased().trimmingCharacters(in: CharacterSet(charactersIn: "[]"))
        if host == "localhost" || host.hasSuffix(".local") || host == "::1" {
            return true
        }
        if isPrivateIPv4(host) { return true }
        return isLocalIPv6(host)
    }

    private static func isPrivateIPv4(_ host: String) -> Bool {
        let octets = host.split(separator: ".").compactMap { Int($0) }
        guard octets.count == 4, octets.allSatisfy({ (0...255).contains($0) }) else { return false }
        switch octets[0] {
        case 10, 127: return true
        case 172: return (16...31).contains(octets[1])
        case 192: return octets[1] == 168
        default: return false
        }
    }

    private static func isLocalIPv6(_ host: String) -> Bool {
        guard host.contains(":"),
              let firstHextet = host.split(separator: ":", omittingEmptySubsequences: true).first,
              let value = Int(firstHextet, radix: 16) else { return false }
        // RFC 4193 unique-local fc00::/7 and RFC 4291 link-local fe80::/10.
        return (value & 0xfe00) == 0xfc00 || (value & 0xffc0) == 0xfe80
    }
}
