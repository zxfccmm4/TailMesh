import Foundation

// MARK: - Icon Tint Palette (Apple System Colors)

public enum NodeIconTint: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    case auto
    case blue
    case teal
    case green
    case indigo
    case purple
    case orange
    case pink
    case red
    case gray

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .auto: return String(localized: "icon_tint.auto", defaultValue: "Auto", bundle: .module)
        case .blue: return String(localized: "icon_tint.blue", defaultValue: "Blue", bundle: .module)
        case .teal: return String(localized: "icon_tint.teal", defaultValue: "Teal", bundle: .module)
        case .green: return String(localized: "icon_tint.green", defaultValue: "Green", bundle: .module)
        case .indigo: return String(localized: "icon_tint.indigo", defaultValue: "Indigo", bundle: .module)
        case .purple: return String(localized: "icon_tint.purple", defaultValue: "Purple", bundle: .module)
        case .orange: return String(localized: "icon_tint.orange", defaultValue: "Orange", bundle: .module)
        case .pink: return String(localized: "icon_tint.pink", defaultValue: "Pink", bundle: .module)
        case .red: return String(localized: "icon_tint.red", defaultValue: "Red", bundle: .module)
        case .gray: return String(localized: "icon_tint.gray", defaultValue: "Gray", bundle: .module)
        }
    }
}

// MARK: - Built-in Device & OS Preset Icon Catalog

public enum BuiltInIconCategory: String, CaseIterable, Sendable, Identifiable {
    case apple
    case windowsPC
    case linuxServer
    case androidMobile
    case networkTools

    public var id: String { rawValue }

    public var title: String {
        switch self {
        case .apple:
            return String(localized: "icon_category.apple", defaultValue: "Apple Ecosystem", bundle: .module)
        case .windowsPC:
            return String(localized: "icon_category.windows_pc", defaultValue: "Windows & PC", bundle: .module)
        case .linuxServer:
            return String(localized: "icon_category.linux_server", defaultValue: "Linux & Servers", bundle: .module)
        case .androidMobile:
            return String(localized: "icon_category.android_mobile", defaultValue: "Android & Mobile", bundle: .module)
        case .networkTools:
            return String(localized: "icon_category.network_tools", defaultValue: "Routers & Networking", bundle: .module)
        }
    }

    public var icons: [BuiltInNodeIcon] {
        BuiltInNodeIcon.allCases.filter { $0.category == self }
    }
}

public enum BuiltInNodeIcon: String, CaseIterable, Codable, Sendable, Hashable, Identifiable {
    // Apple Ecosystem
    case appleMacBook
    case appleMacMini
    case appleMacStudio
    case appleMacPro
    case appleIMac
    case appleIPhone
    case appleIPad
    case appleTV
    case appleWatch
    case appleHomePod
    case appleVisionPro

    // Windows & PC
    case windows
    case windowsLaptop
    case windowsServer
    case pcDesktop
    case pcGaming
    case pcMini

    // Linux & Servers
    case linux
    case ubuntu
    case debian
    case alpine
    case arch
    case fedoraRedhat
    case docker
    case proxmox
    case nas
    case raspberryPi
    case cloudVPS

    // Android & Mobile
    case android
    case androidPhone
    case androidTablet
    case androidFold
    case androidTV
    case genericPhone

    // Routers & Networking Tools
    case router
    case exitGateway
    case tailnet
    case surge
    case loon
    case egern
    case clash

    public var id: String { rawValue }

    public var category: BuiltInIconCategory {
        switch self {
        case .appleMacBook, .appleMacMini, .appleMacStudio, .appleMacPro, .appleIMac,
             .appleIPhone, .appleIPad, .appleTV, .appleWatch, .appleHomePod, .appleVisionPro:
            return .apple
        case .windows, .windowsLaptop, .windowsServer, .pcDesktop, .pcGaming, .pcMini:
            return .windowsPC
        case .linux, .ubuntu, .debian, .alpine, .arch, .fedoraRedhat,
             .docker, .proxmox, .nas, .raspberryPi, .cloudVPS:
            return .linuxServer
        case .android, .androidPhone, .androidTablet, .androidFold, .androidTV, .genericPhone:
            return .androidMobile
        case .router, .exitGateway, .tailnet, .surge, .loon, .egern, .clash:
            return .networkTools
        }
    }

    public var displayName: String {
        switch self {
        case .appleMacBook: return "MacBook"
        case .appleMacMini: return "Mac mini"
        case .appleMacStudio: return "Mac Studio"
        case .appleMacPro: return "Mac Pro"
        case .appleIMac: return "iMac"
        case .appleIPhone: return "iPhone"
        case .appleIPad: return "iPad"
        case .appleTV: return "Apple TV"
        case .appleWatch: return "Watch"
        case .appleHomePod: return "HomePod"
        case .appleVisionPro: return "Vision Pro"

        case .windows: return "Windows"
        case .windowsLaptop: return String(localized: "icon_preset.windows_laptop", defaultValue: "Win Laptop", bundle: .module)
        case .windowsServer: return "Win Server"
        case .pcDesktop: return String(localized: "icon_preset.pc_desktop", defaultValue: "Desktop PC", bundle: .module)
        case .pcGaming: return String(localized: "icon_preset.pc_gaming", defaultValue: "Gaming PC", bundle: .module)
        case .pcMini: return String(localized: "icon_preset.pc_mini", defaultValue: "Mini PC", bundle: .module)

        case .linux: return "Linux"
        case .ubuntu: return "Ubuntu"
        case .debian: return "Debian"
        case .alpine: return "Alpine"
        case .arch: return "Arch"
        case .fedoraRedhat: return "Fedora/RHEL"
        case .docker: return "Docker"
        case .proxmox: return "PVE / ESXi"
        case .nas: return String(localized: "icon_preset.nas", defaultValue: "NAS", bundle: .module)
        case .raspberryPi: return String(localized: "icon_preset.raspberry_pi", defaultValue: "Raspberry Pi", bundle: .module)
        case .cloudVPS: return String(localized: "icon_preset.cloud_vps", defaultValue: "Cloud Server", bundle: .module)

        case .android: return "Android"
        case .androidPhone: return String(localized: "icon_preset.android_phone", defaultValue: "Android Phone", bundle: .module)
        case .androidTablet: return String(localized: "icon_preset.android_tablet", defaultValue: "Android Tablet", bundle: .module)
        case .androidFold: return String(localized: "icon_preset.android_fold", defaultValue: "Foldable", bundle: .module)
        case .androidTV: return String(localized: "icon_preset.android_tv", defaultValue: "Android TV", bundle: .module)
        case .genericPhone: return String(localized: "icon_preset.generic_phone", defaultValue: "Phone", bundle: .module)

        case .router: return String(localized: "icon_preset.router", defaultValue: "Router", bundle: .module)
        case .exitGateway: return String(localized: "icon_preset.exit_gateway", defaultValue: "Exit Gateway", bundle: .module)
        case .tailnet: return "Tailnet"
        case .surge: return "Surge"
        case .loon: return "Loon"
        case .egern: return "Egern"
        case .clash: return "Clash"
        }
    }

    public var searchKeywords: String {
        let baseKeywords: String = {
            switch self {
            case .appleMacBook: return "apple mac macos laptop notebook"
            case .appleMacMini: return "apple mac macos mini"
            case .appleMacStudio: return "apple mac macos studio"
            case .appleMacPro: return "apple mac macos pro"
            case .appleIMac: return "apple mac macos imac desktop"
            case .appleIPhone: return "apple ios iphone phone"
            case .appleIPad: return "apple ipados ipad tablet"
            case .appleTV: return "apple tvos appletv tv"
            case .appleWatch: return "apple watchos watch"
            case .appleHomePod: return "apple homepod speaker"
            case .appleVisionPro: return "apple visionos visionpro headset"
            case .windows: return "win windows pc microsoft"
            case .windowsLaptop: return "win windows laptop notebook pc"
            case .windowsServer: return "win windows server"
            case .pcDesktop: return "pc desktop computer"
            case .pcGaming: return "pc gaming game"
            case .pcMini: return "pc mini nuc"
            case .linux: return "linux gnu tux server"
            case .ubuntu: return "linux ubuntu debian"
            case .debian: return "linux debian"
            case .alpine: return "linux alpine container"
            case .arch: return "linux arch manjaro"
            case .fedoraRedhat: return "linux fedora centos rhel rocky alma redhat"
            case .docker: return "docker container k8s pod"
            case .proxmox: return "proxmox pve esxi vmware vm virtualization"
            case .nas: return "nas synology qnap truenas unraid storage"
            case .raspberryPi: return "raspberry pi raspi arm orangepi"
            case .cloudVPS: return "vps cloud aws gcp azure oracle aliyun server"
            case .android: return "android google"
            case .androidPhone: return "android phone pixel xiaomi samsung huawei vivo oppo"
            case .androidTablet: return "android tablet pad"
            case .androidFold: return "android fold flip phone"
            case .androidTV: return "android tv box"
            case .genericPhone: return "phone mobile smartphone"
            case .router: return "router openwrt istoreos gateway mikrotik"
            case .exitGateway: return "exit node gateway globe"
            case .tailnet: return "tailscale headscale mesh vpn"
            case .surge: return "surge proxy"
            case .loon: return "loon proxy"
            case .egern: return "egern proxy"
            case .clash: return "clash mihomo stash shadowrocket singbox proxy"
            }
        }()
        let localizedExtra: String = {
            switch self {
            case .appleMacBook: return String(localized: "icon_keywords.apple_macbook", defaultValue: "laptop", bundle: .module)
            case .appleMacMini: return String(localized: "icon_keywords.apple_macmini", defaultValue: "mini", bundle: .module)
            case .appleMacStudio: return String(localized: "icon_keywords.apple_macstudio", defaultValue: "studio", bundle: .module)
            case .appleMacPro: return String(localized: "icon_keywords.apple_macpro", defaultValue: "workstation", bundle: .module)
            case .appleIMac: return String(localized: "icon_keywords.apple_imac", defaultValue: "all-in-one", bundle: .module)
            case .appleIPhone: return String(localized: "icon_keywords.apple_iphone", defaultValue: "phone", bundle: .module)
            case .appleIPad: return String(localized: "icon_keywords.apple_ipad", defaultValue: "tablet", bundle: .module)
            case .appleTV: return String(localized: "icon_keywords.apple_tv", defaultValue: "tv", bundle: .module)
            case .appleWatch: return String(localized: "icon_keywords.apple_watch", defaultValue: "watch", bundle: .module)
            case .appleHomePod: return String(localized: "icon_keywords.apple_homepod", defaultValue: "speaker", bundle: .module)
            case .appleVisionPro: return String(localized: "icon_keywords.apple_visionpro", defaultValue: "headset", bundle: .module)
            case .windows: return String(localized: "icon_keywords.windows", defaultValue: "microsoft", bundle: .module)
            case .windowsLaptop: return String(localized: "icon_keywords.windows_laptop", defaultValue: "laptop", bundle: .module)
            case .windowsServer: return String(localized: "icon_keywords.windows_server", defaultValue: "server", bundle: .module)
            case .pcDesktop: return String(localized: "icon_keywords.pc_desktop", defaultValue: "desktop computer", bundle: .module)
            case .pcGaming: return String(localized: "icon_keywords.pc_gaming", defaultValue: "gaming", bundle: .module)
            case .pcMini: return String(localized: "icon_keywords.pc_mini", defaultValue: "mini pc", bundle: .module)
            case .linux: return String(localized: "icon_keywords.linux", defaultValue: "server", bundle: .module)
            case .ubuntu: return String(localized: "icon_keywords.ubuntu", defaultValue: "ubuntu", bundle: .module)
            case .debian, .alpine, .arch, .fedoraRedhat, .tailnet: return ""
            case .docker: return String(localized: "icon_keywords.docker", defaultValue: "container", bundle: .module)
            case .proxmox: return String(localized: "icon_keywords.proxmox", defaultValue: "virtualization", bundle: .module)
            case .nas: return String(localized: "icon_keywords.nas", defaultValue: "storage", bundle: .module)
            case .raspberryPi: return String(localized: "icon_keywords.raspberry_pi", defaultValue: "raspberry pi", bundle: .module)
            case .cloudVPS: return String(localized: "icon_keywords.cloud_vps", defaultValue: "cloud", bundle: .module)
            case .android: return String(localized: "icon_keywords.android", defaultValue: "android", bundle: .module)
            case .androidPhone: return String(localized: "icon_keywords.android_phone", defaultValue: "android phone", bundle: .module)
            case .androidTablet: return String(localized: "icon_keywords.android_tablet", defaultValue: "android tablet", bundle: .module)
            case .androidFold: return String(localized: "icon_keywords.android_fold", defaultValue: "foldable phone", bundle: .module)
            case .androidTV: return String(localized: "icon_keywords.android_tv", defaultValue: "tv box", bundle: .module)
            case .genericPhone: return String(localized: "icon_keywords.generic_phone", defaultValue: "mobile phone", bundle: .module)
            case .router: return String(localized: "icon_keywords.router", defaultValue: "router gateway", bundle: .module)
            case .exitGateway: return String(localized: "icon_keywords.exit_gateway", defaultValue: "exit node", bundle: .module)
            case .surge, .loon, .egern, .clash: return String(localized: "icon_keywords.proxy", defaultValue: "proxy", bundle: .module)
            }
        }()
        return "\(displayName) \(rawValue) \(baseKeywords) \(localizedExtra)".lowercased()
    }

    public var fallbackSFSymbol: String {
        switch self {
        case .appleMacBook: return "laptopcomputer"
        case .appleMacMini: return "macmini"
        case .appleMacStudio: return "macstudio"
        case .appleMacPro: return "macpro.gen3"
        case .appleIMac: return "desktopcomputer"
        case .appleIPhone: return "iphone"
        case .appleIPad: return "ipad"
        case .appleTV: return "appletv"
        case .appleWatch: return "applewatch"
        case .appleHomePod: return "homepodmini"
        case .appleVisionPro: return "visionpro"
        case .windows, .pcDesktop: return "desktopcomputer"
        case .windowsLaptop: return "laptopcomputer"
        case .windowsServer, .linux, .ubuntu, .debian, .alpine, .arch, .fedoraRedhat: return "server.rack"
        case .pcGaming: return "gamecontroller"
        case .pcMini: return "macmini"
        case .docker: return "shippingbox"
        case .proxmox: return "cpu"
        case .nas: return "externaldrive.connected.to.line.below"
        case .raspberryPi: return "memorychip"
        case .cloudVPS: return "cloud"
        case .android, .androidPhone, .androidFold, .genericPhone: return "smartphone"
        case .androidTablet: return "ipad.landscape"
        case .androidTV: return "tv"
        case .router: return "wifi.router"
        case .exitGateway: return "globe"
        case .tailnet: return "network"
        case .surge: return "bolt.horizontal.circle.fill"
        case .loon: return "paperplane.circle.fill"
        case .egern: return "shield.lefthalf.filled"
        case .clash: return "arrow.triangle.branch"
        }
    }

    public var defaultTint: NodeIconTint {
        switch self {
        case .appleMacBook, .appleMacMini, .appleIMac, .appleIPhone, .appleIPad:
            return .blue
        case .appleMacStudio, .appleTV, .appleVisionPro:
            return .indigo
        case .appleMacPro:
            return .gray
        case .appleWatch:
            return .pink
        case .appleHomePod:
            return .orange
        case .windows, .windowsLaptop, .windowsServer:
            return .blue
        case .pcDesktop, .pcMini:
            return .indigo
        case .pcGaming:
            return .purple
        case .linux:
            return .gray
        case .ubuntu:
            return .orange
        case .debian:
            return .red
        case .alpine:
            return .teal
        case .arch:
            return .blue
        case .fedoraRedhat:
            return .indigo
        case .docker:
            return .blue
        case .proxmox:
            return .purple
        case .nas:
            return .orange
        case .raspberryPi:
            return .pink
        case .cloudVPS:
            return .teal
        case .android, .androidPhone, .androidTablet, .androidFold, .androidTV:
            return .green
        case .genericPhone:
            return .blue
        case .router, .exitGateway:
            return .teal
        case .tailnet:
            return .blue
        case .surge:
            return .blue
        case .loon:
            return .indigo
        case .egern:
            return .purple
        case .clash:
            return .orange
        }
    }
}

// MARK: - Per-Node Icon Assignment

public enum NodeIconAssignment: Codable, Sendable, Hashable {
    case preset(BuiltInNodeIcon)
    case sfSymbol(name: String, tint: NodeIconTint = .auto)
    case remoteImage(url: String, label: String? = nil, packID: UUID? = nil)
}

// MARK: - Smart Default Icon Recommendation

public struct ResolvedSFSymbol: Sendable, Hashable {
    public let symbolName: String
    public let tint: NodeIconTint

    public init(symbolName: String, tint: NodeIconTint) {
        self.symbolName = symbolName
        self.tint = tint
    }
}

public enum SmartNodeIconResolver {
    /// Suggests the best built-in icon (Apple ecosystem, Windows/PC, Linux distros, Android, routers & proxy tools).
    public static func defaultPreset(for node: HSNode) -> BuiltInNodeIcon {
        let lowerName = "\(node.displayName) \(node.name)".lowercased()
        let lowerDistro = (node.enrichment?.distroName ?? "").lowercased()
        let lowerOS = (node.enrichment?.os ?? "").lowercased()
        let lowerTags = node.tags.joined(separator: " ").lowercased()
        let combined = "\(lowerName) \(lowerDistro) \(lowerTags)"

        // 1. Router / Gateway / OpenWrt / iStoreOS
        if combined.contains("router") || combined.contains("openwrt") || combined.contains("istore")
            || combined.contains("gateway") || combined.contains("mikrotik") || combined.contains("ikuai")
            || combined.contains("opnsense") || combined.contains("pfsense") {
            return .router
        }

        // 2. Proxy / Tunnel clients
        if lowerName.contains("surge") { return .surge }
        if lowerName.contains("loon") { return .loon }
        if lowerName.contains("egern") { return .egern }
        if lowerName.contains("stash") || lowerName.contains("clash") || lowerName.contains("mihomo") || lowerName.contains("sing-box") {
            return .clash
        }

        // 3. Specific Apple hardware names
        if lowerName.contains("macmini") || lowerName.contains("mac-mini") || lowerName.contains("mac mini") {
            return .appleMacMini
        }
        if lowerName.contains("macstudio") || lowerName.contains("mac-studio") {
            return .appleMacStudio
        }
        if lowerName.contains("macpro") || lowerName.contains("mac-pro") {
            return .appleMacPro
        }
        if lowerName.contains("imac") {
            return .appleIMac
        }
        if lowerName.contains("appletv") || lowerName.contains("apple-tv") || lowerOS == "tvos" {
            return .appleTV
        }
        if lowerName.contains("homepod") {
            return .appleHomePod
        }
        if lowerName.contains("vision") {
            return .appleVisionPro
        }
        if lowerName.contains("watch") {
            return .appleWatch
        }
        if lowerName.contains("ipad") || lowerOS == "ipados" {
            return .appleIPad
        }
        if lowerName.contains("iphone") {
            return .appleIPhone
        }

        // 4. Infrastructure / NAS / Virtualization / Cloud
        if combined.contains("nas") || combined.contains("synology") || combined.contains("qnap") || combined.contains("truenas") || combined.contains("unraid") {
            return .nas
        }
        if combined.contains("docker") || combined.contains("k8s") || combined.contains("kube") || combined.contains("container") {
            return .docker
        }
        if combined.contains("pve") || combined.contains("proxmox") || combined.contains("esxi") {
            return .proxmox
        }
        if combined.contains("raspberry") || combined.contains("raspi") || combined.contains("orangepi") {
            return .raspberryPi
        }
        if combined.contains("vps") || combined.contains("cloud") || combined.contains("aws") || combined.contains("gcp") || combined.contains("oracle") || combined.contains("aliyun") {
            return .cloudVPS
        }

        // 5. Linux Distros
        if lowerDistro.contains("ubuntu") || lowerName.contains("ubuntu") { return .ubuntu }
        if lowerDistro.contains("debian") || lowerName.contains("debian") { return .debian }
        if lowerDistro.contains("alpine") || lowerName.contains("alpine") { return .alpine }
        if lowerDistro.contains("arch") || lowerName.contains("arch") { return .arch }
        if lowerDistro.contains("fedora") || lowerDistro.contains("centos") || lowerDistro.contains("rhel") || lowerDistro.contains("rocky") {
            return .fedoraRedhat
        }

        // 6. Android device subtypes
        if lowerOS == "android" || lowerName.contains("android") || lowerName.contains("pixel") || lowerName.contains("xiaomi") || lowerName.contains("samsung") || lowerName.contains("oneplus") {
            if lowerName.contains("tab") || lowerName.contains("pad") { return .androidTablet }
            if lowerName.contains("fold") || lowerName.contains("flip") { return .androidFold }
            if lowerName.contains("tv") || lowerName.contains("box") { return .androidTV }
            return .android
        }

        // 7. Exit node fallback
        if node.isExitNode {
            return .exitGateway
        }

        // 8. OS-based defaults
        switch lowerOS {
        case "ios":
            return .appleIPhone
        case "ipados":
            return .appleIPad
        case "macos":
            return .appleMacBook
        case "windows":
            if lowerName.contains("server") { return .windowsServer }
            return .windows
        case "android":
            return .android
        case "linux":
            return .linux
        default:
            return .tailnet
        }
    }

    /// SF Symbol fallback for contexts where only a symbol name is needed.
    public static func defaultSymbol(for node: HSNode) -> ResolvedSFSymbol {
        let preset = defaultPreset(for: node)
        return ResolvedSFSymbol(symbolName: preset.fallbackSFSymbol, tint: preset.defaultTint)
    }

    /// Extracts a meaningful family prefix for batch icon assignment (e.g. "egern-1" -> "egern", "surge-mac-6" -> "surge-mac").
    public static func siblingPrefix(for displayName: String) -> String? {
        let trimmed = displayName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 3 else { return nil }
        if let range = trimmed.range(of: #"[-_]\d+$"#, options: .regularExpression) {
            let prefix = String(trimmed[..<range.lowerBound])
            return prefix.count >= 2 ? prefix : nil
        }
        return trimmed
    }
}

// MARK: - Imported Icon Pack Models (Loon / QuanX / Surge / ginibond tubiao.json Format)

public struct IconPackEntry: Codable, Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let url: String

    public init(id: String? = nil, name: String, url: String) {
        self.name = name
        self.url = url
        self.id = id ?? "\(name)|\(url)"
    }
}

public struct ImportedIconPack: Codable, Sendable, Hashable, Identifiable {
    public let id: UUID
    public var name: String
    public var description: String?
    public var sourceURL: String?
    public var icons: [IconPackEntry]
    public var updatedAt: Date

    public init(
        id: UUID = UUID(),
        name: String,
        description: String? = nil,
        sourceURL: String? = nil,
        icons: [IconPackEntry],
        updatedAt: Date = Date()
    ) {
        self.id = id
        self.name = name
        self.description = description
        self.sourceURL = sourceURL
        self.icons = icons
        self.updatedAt = updatedAt
    }
}

// MARK: - Icon Pack JSON Parser

public enum IconPackError: LocalizedError, Sendable, Equatable {
    case invalidJSON(String)
    case emptyPack
    case invalidURL(String)
    case networkFailure(String)

    public var errorDescription: String? {
        switch self {
        case .invalidJSON(let detail):
            return String(
                localized: "icon_pack.error.invalid_json",
                defaultValue: "Invalid icon pack JSON: \(detail)",
                bundle: .module
            )
        case .emptyPack:
            return String(
                localized: "icon_pack.error.empty_pack",
                defaultValue: "The icon pack contains no valid entries (requires an icons array with name and url fields).",
                bundle: .module
            )
        case .invalidURL(let raw):
            return String(
                localized: "icon_pack.error.invalid_url",
                defaultValue: "Invalid icon pack URL: \(raw)",
                bundle: .module
            )
        case .networkFailure(let detail):
            return String(
                localized: "icon_pack.error.network_failure",
                defaultValue: "Failed to download icon pack: \(detail)",
                bundle: .module
            )
        }
    }
}

public enum IconPackParser {
    private struct RawPack: Decodable {
        let name: String?
        let description: String?
        let icons: [RawIcon]
    }

    private struct RawIcon: Decodable {
        let name: String?
        let url: String?
    }

    /// Parses JSON compatible with Loon / QuanX / Surge / ginibond `tubiao.json`:
    /// `{ "name": "...", "description": "...", "icons": [{ "name": "...", "url": "..." }] }`
    public static func parse(
        data: Data,
        sourceURL: String? = nil,
        existingID: UUID? = nil,
        fallbackName: String? = nil
    ) throws -> ImportedIconPack {
        let sanitized = sanitizeJSONData(data)
        let decoded: RawPack
        do {
            decoded = try JSONDecoder().decode(RawPack.self, from: sanitized)
        } catch {
            throw IconPackError.invalidJSON(error.localizedDescription)
        }

        var seenKeys = Set<String>()
        var entries: [IconPackEntry] = []
        entries.reserveCapacity(decoded.icons.count)

        for (index, raw) in decoded.icons.enumerated() {
            let trimmedURL = (raw.url ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !trimmedURL.isEmpty,
                  let parsedURL = Self.resolveURL(trimmedURL),
                  let scheme = parsedURL.scheme?.lowercased(),
                  scheme == "https" || scheme == "http" else {
                continue
            }

            let rawName = (raw.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let resolvedName = rawName.isEmpty
                ? parsedURL.deletingPathExtension().lastPathComponent
                : rawName
            let dedupeKey = "\(resolvedName.lowercased())|\(parsedURL.absoluteString)"
            guard !seenKeys.contains(dedupeKey) else { continue }
            seenKeys.insert(dedupeKey)

            entries.append(
                IconPackEntry(
                    id: "\(index)-\(parsedURL.absoluteString)",
                    name: resolvedName.isEmpty ? "Icon \(index + 1)" : resolvedName,
                    url: parsedURL.absoluteString
                )
            )
        }

        guard !entries.isEmpty else {
            throw IconPackError.emptyPack
        }

        let packName: String = {
            let trimmed = (decoded.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            if !trimmed.isEmpty { return trimmed }
            if let sourceURL, let url = URL(string: sourceURL) {
                let stem = url.deletingPathExtension().lastPathComponent
                if !stem.isEmpty { return stem }
            }
            return fallbackName ?? String(
                localized: "icon_pack.default_name",
                defaultValue: "Custom Icon Pack",
                bundle: .module
            )
        }()

        let desc = decoded.description?.trimmingCharacters(in: .whitespacesAndNewlines)
        return ImportedIconPack(
            id: existingID ?? UUID(),
            name: packName,
            description: (desc?.isEmpty == true) ? nil : desc,
            sourceURL: sourceURL?.trimmingCharacters(in: .whitespacesAndNewlines),
            icons: entries,
            updatedAt: Date()
        )
    }

    public static func resolveURL(_ raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if let direct = URL(string: trimmed), direct.scheme != nil {
            return direct
        }
        if let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlFragmentAllowed),
           let url = URL(string: encoded), url.scheme != nil {
            return url
        }
        return nil
    }

    /// Strips UTF-8 BOM and removes trailing commas before `]` or `}` commonly found in hand-edited icon pack JSONs.
    private static func sanitizeJSONData(_ data: Data) -> Data {
        guard var text = String(data: data, encoding: .utf8) else {
            return data
        }
        if text.hasPrefix("\u{FEFF}") {
            text.removeFirst()
        }
        if let regex = try? NSRegularExpression(pattern: #",(\s*[\]\}])"#, options: []) {
            let range = NSRange(text.startIndex..<text.endIndex, in: text)
            text = regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: "$1")
        }
        return Data(text.utf8)
    }
}

// MARK: - Persistence Store (Local Disk + Optional iCloud KVS Sync)

public final class NodeIconStore: @unchecked Sendable {
    private let directoryURL: URL
    private let bindingsFileURL: URL
    private let packsFileURL: URL
    private let icloudBindingsKey = "tailmesh.nodeIconBindings.v1"

    public init(directoryURL: URL? = nil) {
        if let directoryURL {
            self.directoryURL = directoryURL
        } else if let container = FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: TailMeshSharedIdentifiers.appGroupID) {
            self.directoryURL = container.appendingPathComponent("NodeIcons", isDirectory: true)
        } else {
            let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
                ?? FileManager.default.temporaryDirectory
            self.directoryURL = appSupport.appendingPathComponent("TailMesh/NodeIcons", isDirectory: true)
        }
        self.bindingsFileURL = self.directoryURL.appendingPathComponent("bindings.json")
        self.packsFileURL = self.directoryURL.appendingPathComponent("packs.json")
    }

    public static func bindingKey(serverID: UUID, nodeID: String) -> String {
        "\(serverID.uuidString):\(nodeID)"
    }

    public func loadBindings() -> [String: NodeIconAssignment] {
        guard let data = try? Data(contentsOf: bindingsFileURL),
              let decoded = try? JSONDecoder().decode([String: NodeIconAssignment].self, from: data) else {
            return [:]
        }
        return decoded
    }

    public func saveBindings(_ bindings: [String: NodeIconAssignment], syncToICloud: Bool = false) {
        ensureDirectory()
        if let data = try? JSONEncoder().encode(bindings) {
            try? data.write(to: bindingsFileURL, options: .atomic)
            if syncToICloud {
                let kvs = NSUbiquitousKeyValueStore.default
                kvs.set(data, forKey: icloudBindingsKey)
                kvs.synchronize()
            }
        }
    }

    public func mergeBindingsFromICloud() -> [String: NodeIconAssignment] {
        var merged = loadBindings()
        if let data = NSUbiquitousKeyValueStore.default.data(forKey: icloudBindingsKey),
           let remote = try? JSONDecoder().decode([String: NodeIconAssignment].self, from: data) {
            for (k, v) in remote where merged[k] == nil {
                merged[k] = v
            }
            saveBindings(merged, syncToICloud: false)
        }
        return merged
    }

    public func loadPacks() -> [ImportedIconPack] {
        guard let data = try? Data(contentsOf: packsFileURL),
              let decoded = try? JSONDecoder().decode([ImportedIconPack].self, from: data) else {
            return []
        }
        return decoded
    }

    public func savePacks(_ packs: [ImportedIconPack]) {
        ensureDirectory()
        if let data = try? JSONEncoder().encode(packs) {
            try? data.write(to: packsFileURL, options: .atomic)
        }
    }

    private func ensureDirectory() {
        try? FileManager.default.createDirectory(at: directoryURL, withIntermediateDirectories: true)
    }
}
