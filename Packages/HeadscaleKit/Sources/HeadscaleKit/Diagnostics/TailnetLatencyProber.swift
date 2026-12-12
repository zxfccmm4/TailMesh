import Darwin
import Foundation

public enum LatencyProbeResult: Sendable, Hashable {
    case measured(Double)
    case timeout
}

/// Measures IPv4 ICMP Echo RTT using Darwin's unprivileged SOCK_DGRAM + IPPROTO_ICMP socket,
/// which works inside both iOS and macOS App Sandboxes without root privileges.
public struct TailnetLatencyProber: Sendable {
    public let timeoutSeconds: Double
    public let maxConcurrency: Int

    public init(timeoutSeconds: Double = 1.0, maxConcurrency: Int = 12) {
        self.timeoutSeconds = timeoutSeconds
        self.maxConcurrency = max(1, maxConcurrency)
    }

    public func probeAll(ipv4Addresses: [String]) async -> [String: LatencyProbeResult] {
        let unique = Array(NSOrderedSet(array: ipv4Addresses).compactMap { $0 as? String })
            .filter { !$0.contains(":") && !$0.isEmpty }
        guard !unique.isEmpty else { return [:] }

        let timeout = self.timeoutSeconds
        let limit = self.maxConcurrency

        return await withTaskGroup(of: (String, LatencyProbeResult).self) { group in
            var results: [String: LatencyProbeResult] = [:]
            var iterator = unique.makeIterator()

            for _ in 0..<min(limit, unique.count) {
                if let nextIP = iterator.next() {
                    group.addTask {
                        let rtt = Self.pingBlocking(ip: nextIP, timeoutSeconds: timeout)
                        return (nextIP, rtt.map { .measured($0) } ?? .timeout)
                    }
                }
            }

            for await (ip, result) in group {
                results[ip] = result
                if let nextIP = iterator.next() {
                    group.addTask {
                        let rtt = Self.pingBlocking(ip: nextIP, timeoutSeconds: timeout)
                        return (nextIP, rtt.map { .measured($0) } ?? .timeout)
                    }
                }
            }

            return results
        }
    }

    public static func pingBlocking(ip: String, timeoutSeconds: Double = 1.0) -> Double? {
        var destAddr = sockaddr_in()
        destAddr.sin_len = UInt8(MemoryLayout<sockaddr_in>.size)
        destAddr.sin_family = sa_family_t(AF_INET)
        destAddr.sin_port = 0

        guard inet_pton(AF_INET, ip, &destAddr.sin_addr) == 1 else {
            return nil
        }

        let fd = socket(AF_INET, SOCK_DGRAM, IPPROTO_ICMP)
        guard fd >= 0 else { return nil }
        defer { close(fd) }

        let identifier = UInt16.random(in: 1...UInt16.max)
        let sequence: UInt16 = 1

        var packet = [UInt8](repeating: 0, count: 16)
        packet[0] = 8 // ICMP Echo Request
        packet[1] = 0 // Code 0
        packet[4] = UInt8(identifier >> 8)
        packet[5] = UInt8(identifier & 0xFF)
        packet[6] = UInt8(sequence >> 8)
        packet[7] = UInt8(sequence & 0xFF)
        let nonce = UInt64.random(in: 0...UInt64.max)
        for i in 0..<8 {
            packet[8 + i] = UInt8((nonce >> (i * 8)) & 0xFF)
        }

        let checksum = icmpChecksum(packet)
        packet[2] = UInt8(checksum >> 8)
        packet[3] = UInt8(checksum & 0xFF)

        let clock = ContinuousClock()
        let start = clock.now

        let sentBytes: ssize_t = withUnsafePointer(to: &destAddr) { ptr in
            ptr.withMemoryRebound(to: sockaddr.self, capacity: 1) { saPtr in
                packet.withUnsafeBytes { buf in
                    sendto(fd, buf.baseAddress, buf.count, 0, saPtr, socklen_t(MemoryLayout<sockaddr_in>.size))
                }
            }
        }
        guard sentBytes == packet.count else { return nil }

        let deadline = start + Duration.seconds(timeoutSeconds)
        var recvBuffer = [UInt8](repeating: 0, count: 512)

        while clock.now < deadline {
            let remaining = deadline - clock.now
            let remainingMs = max(
                1,
                Int32(remaining.components.seconds * 1000) + Int32(remaining.components.attoseconds / 1_000_000_000_000_000)
            )

            var pfd = pollfd(fd: fd, events: Int16(POLLIN), revents: 0)
            let ready = poll(&pfd, 1, remainingMs)
            if ready <= 0 {
                return nil
            }
            guard (pfd.revents & Int16(POLLIN)) != 0 else {
                return nil
            }

            let received = recvBuffer.withUnsafeMutableBytes { buf in
                recv(fd, buf.baseAddress, buf.count, 0)
            }
            guard received >= 8 else { continue }

            let end = clock.now
            // Darwin SOCK_DGRAM ICMP socket may prepend the IPv4 header.
            var offset = 0
            if (recvBuffer[0] >> 4) == 4 {
                let ihl = Int(recvBuffer[0] & 0x0F) * 4
                if ihl >= 20 && received >= ihl + 8 {
                    offset = ihl
                }
            }

            let icmpType = recvBuffer[offset]
            let replySeq = (UInt16(recvBuffer[offset + 6]) << 8) | UInt16(recvBuffer[offset + 7])

            // Verify Echo Reply (type 0) and matching sequence + payload nonce.
            guard icmpType == 0, replySeq == sequence else { continue }
            if received >= offset + 16 {
                let payloadMatches = (0..<8).allSatisfy { recvBuffer[offset + 8 + $0] == packet[8 + $0] }
                guard payloadMatches else { continue }
            }

            let elapsed = end - start
            let ms = Double(elapsed.components.seconds) * 1000.0
                + Double(elapsed.components.attoseconds) / 1_000_000_000_000_000.0
            return max(0.1, ms)
        }

        return nil
    }

    static func icmpChecksum(_ data: [UInt8]) -> UInt16 {
        var sum: UInt32 = 0
        var idx = 0
        while idx + 1 < data.count {
            let word = (UInt32(data[idx]) << 8) | UInt32(data[idx + 1])
            sum &+= word
            idx += 2
        }
        if idx < data.count {
            sum &+= UInt32(data[idx]) << 8
        }
        while (sum >> 16) != 0 {
            sum = (sum & 0xFFFF) &+ (sum >> 16)
        }
        return ~UInt16(sum & 0xFFFF)
    }
}
