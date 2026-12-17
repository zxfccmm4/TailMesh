import CryptoKit
import SwiftUI
import HeadscaleKit
#if os(iOS)
import UIKit
typealias PlatformImage = UIImage
#elseif os(macOS)
import AppKit
typealias PlatformImage = NSImage
#endif

// MARK: - NodeIconTint SwiftUI Color Mapping

extension NodeIconTint {
    var swiftUIColor: Color {
        switch self {
        case .auto: return SlackWater.secondary
        case .blue: return SlackWater.blue
        case .teal: return SlackWater.curve
        case .green: return SlackWater.healthyGreen
        case .indigo: return SlackWater.curve
        case .purple: return SlackWater.windViolet
        case .orange: return SlackWater.sunAmber
        case .pink: return SlackWater.lowRed
        case .red: return SlackWater.nowRed
        case .gray: return SlackWater.secondary
        }
    }

    var badgeBackground: Color {
        switch self {
        case .auto: return SlackWater.controlFill
        default: return swiftUIColor.opacity(0.13)
        }
    }
}

// MARK: - SF Symbol Availability Checker

enum SFSymbolValidator {
    static func isValid(_ rawName: String) -> Bool {
        let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return false }
        #if os(iOS)
        return UIImage(systemName: name) != nil
        #elseif os(macOS)
        return NSImage(systemSymbolName: name, accessibilityDescription: nil) != nil
        #endif
    }
}

// MARK: - Memory + Disk Remote Icon Cache

final class NodeIconImageCache: @unchecked Sendable {
    static let shared = NodeIconImageCache()

    private let memory = NSCache<NSString, PlatformImage>()
    private let cacheDir: URL
    private let inflightLock = NSLock()
    private var inflightTasks: [String: Task<PlatformImage?, Never>] = [:]

    private init() {
        memory.countLimit = 400
        let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        self.cacheDir = caches.appendingPathComponent("TailMeshIcons", isDirectory: true)
        try? FileManager.default.createDirectory(at: cacheDir, withIntermediateDirectories: true)
    }

    func memoryCachedImage(for urlString: String) -> PlatformImage? {
        memory.object(forKey: urlString as NSString)
    }

    func loadImage(for urlString: String) async -> PlatformImage? {
        if let hit = memory.object(forKey: urlString as NSString) {
            return hit
        }

        // Check disk cache off main thread
        let diskURL = diskPath(for: urlString)
        if let data = try? Data(contentsOf: diskURL),
           let img = decodeImage(from: data) {
            memory.setObject(img, forKey: urlString as NSString)
            return img
        }

        // Deduplicate concurrent fetches for the same URL
        let existingTask: Task<PlatformImage?, Never>? = inflightLock.withLock {
            inflightTasks[urlString]
        }
        if let existingTask {
            return await existingTask.value
        }

        let fetchTask = Task<PlatformImage?, Never> { [weak self] in
            defer {
                self?.inflightLock.withLock {
                    _ = self?.inflightTasks.removeValue(forKey: urlString)
                }
            }
            guard let url = IconPackParser.resolveURL(urlString) else { return nil }
            var request = URLRequest(url: url)
            request.timeoutInterval = 15
            request.cachePolicy = .returnCacheDataElseLoad
            guard let (data, response) = try? await URLSession.shared.data(for: request) else {
                return nil
            }
            if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                return nil
            }
            guard let img = self?.decodeImage(from: data) else { return nil }
            try? data.write(to: diskURL, options: .atomic)
            self?.memory.setObject(img, forKey: urlString as NSString)
            return img
        }

        inflightLock.withLock {
            inflightTasks[urlString] = fetchTask
        }
        return await fetchTask.value
    }

    private func diskPath(for urlString: String) -> URL {
        let digest = SHA256.hash(data: Data(urlString.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return cacheDir.appendingPathComponent("\(hex).img")
    }

    private func decodeImage(from data: Data) -> PlatformImage? {
        #if os(iOS)
        return UIImage(data: data)
        #elseif os(macOS)
        return NSImage(data: data)
        #endif
    }
}

// MARK: - Cached Remote Icon Image View

struct CachedRemoteIconView: View {
    let urlString: String
    var fallbackSymbol: String = "photo"
    var fallbackTint: Color = .secondary

    @State private var loadedImage: PlatformImage?
    @State private var failed = false

    init(urlString: String, fallbackSymbol: String = "photo", fallbackTint: Color = .secondary) {
        self.urlString = urlString
        self.fallbackSymbol = fallbackSymbol
        self.fallbackTint = fallbackTint
        _loadedImage = State(initialValue: NodeIconImageCache.shared.memoryCachedImage(for: urlString))
    }

    var body: some View {
        Group {
            if let loadedImage {
                swiftUIImage(loadedImage)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else if failed {
                Image(systemName: fallbackSymbol)
                    .symbolRenderingMode(.hierarchical)
                    .foregroundStyle(fallbackTint)
            } else {
                ProgressView()
                    .controlSize(.mini)
            }
        }
        .task(id: urlString) {
            if let hit = NodeIconImageCache.shared.memoryCachedImage(for: urlString) {
                loadedImage = hit
                failed = false
                return
            }
            failed = false
            let img = await NodeIconImageCache.shared.loadImage(for: urlString)
            if let img {
                loadedImage = img
            } else {
                failed = true
            }
        }
    }

    private func swiftUIImage(_ image: PlatformImage) -> Image {
        #if os(iOS)
        Image(uiImage: image)
        #elseif os(macOS)
        Image(nsImage: image)
        #endif
    }
}

// MARK: - Unified Node Icon Avatar (Custom SF Symbol / Imported Icon Pack / Smart Default)

struct NodeIconAvatar: View {
    let node: HSNode
    let assignment: NodeIconAssignment?
    var size: CGFloat = 34
    var circular: Bool = false

    private var cornerRadius: CGFloat {
        circular ? size / 2 : max(7, size * 0.27)
    }

    private var smartPreset: BuiltInNodeIcon {
        SmartNodeIconResolver.defaultPreset(for: node)
    }

    private var smartFallback: ResolvedSFSymbol {
        SmartNodeIconResolver.defaultSymbol(for: node)
    }

    var body: some View {
        Group {
            switch assignment {
            case .preset(let preset):
                BuiltInNodeIconBadge(icon: preset, size: size, circular: circular)

            case .remoteImage(let url, _, _):
                CachedRemoteIconView(
                    urlString: url,
                    fallbackSymbol: smartFallback.symbolName,
                    fallbackTint: smartFallback.tint.swiftUIColor
                )
                .padding(size * 0.08)
                .frame(width: size, height: size)
                .background(AppleSurface.subtleFill, in: shape)
                .clipShape(shape)

            case .sfSymbol(let rawName, let tint):
                let validName = SFSymbolValidator.isValid(rawName) ? rawName : smartFallback.symbolName
                let resolvedTint = tint == .auto ? smartFallback.tint : tint
                symbolBadge(name: validName, tint: resolvedTint)

            case .none:
                BuiltInNodeIconBadge(icon: smartPreset, size: size, circular: circular)
            }
        }
    }

    private var shape: RoundedRectangle {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
    }

    private func symbolBadge(name: String, tint: NodeIconTint) -> some View {
        Image(systemName: name)
            .font(.system(size: size * 0.48, weight: .semibold))
            .symbolRenderingMode(.hierarchical)
            .foregroundStyle(tint.swiftUIColor)
            .frame(width: size, height: size)
            .background(tint.badgeBackground, in: shape)
    }
}

// MARK: - Curated Apple SF Symbols Catalog for Node Customization

struct SFSymbolCategory: Identifiable {
    let id: String
    let title: String
    let symbols: [String]

    static var catalog: [SFSymbolCategory] {
        [
            SFSymbolCategory(
                id: "apple",
                title: String(localized: "nodes.icon_picker.sf_category.apple", defaultValue: "Apple Ecosystem"),
                symbols: [
                    "macbook", "laptopcomputer", "macmini", "macmini.fill",
                    "macstudio", "macstudio.fill", "macpro.gen3", "desktopcomputer",
                    "display", "display.2", "iphone", "iphone.gen3",
                    "ipad", "ipad.landscape", "appletv", "appletv.fill",
                    "homepod", "homepodmini", "applewatch", "visionpro",
                    "airpodspro", "airport.extreme"
                ]
            ),
            SFSymbolCategory(
                id: "pc-windows",
                title: String(localized: "nodes.icon_picker.sf_category.pc_windows", defaultValue: "PC & Workstations"),
                symbols: [
                    "desktopcomputer", "laptopcomputer", "display", "display.2",
                    "pc", "keyboard", "computermouse", "gamecontroller",
                    "gamecontroller.fill", "square.grid.2x2", "square.grid.2x2.fill", "window.casement",
                    "cpu", "cpu.fill", "memorychip", "internaldrive"
                ]
            ),
            SFSymbolCategory(
                id: "mobile-android",
                title: String(localized: "nodes.icon_picker.sf_category.mobile_android", defaultValue: "Phones, Tablets & Mobile"),
                symbols: [
                    "smartphone", "iphone", "ipad", "ipad.landscape",
                    "book.pages", "platter.filled.bottom.and.arrow.down.iphone", "tv", "play.tv",
                    "camera", "video", "headphones", "car"
                ]
            ),
            SFSymbolCategory(
                id: "linux-infra",
                title: String(localized: "nodes.icon_picker.sf_category.linux_infra", defaultValue: "Linux, Servers, NAS & Cloud"),
                symbols: [
                    "server.rack", "terminal", "apple.terminal", "externaldrive.connected.to.line.below",
                    "externaldrive.fill", "opticaldiscdrive", "shippingbox", "shippingbox.fill",
                    "cylinder.split.1x2", "cloud", "cloud.fill", "cpu",
                    "memorychip", "wrench.and.screwdriver", "gearshape.2", "bolt.shield"
                ]
            ),
            SFSymbolCategory(
                id: "network",
                title: String(localized: "nodes.icon_picker.sf_category.network", defaultValue: "Routers, Mesh & Proxies"),
                symbols: [
                    "wifi.router", "network", "globe", "antenna.radiowaves.left.and.right",
                    "bolt.horizontal.circle.fill", "paperplane.circle.fill", "shield.lefthalf.filled", "arrow.triangle.branch",
                    "point.3.connected.trianglepath.dotted", "personalhotspot", "cable.connector", "lock.shield",
                    "key.fill", "house", "building.2", "star.fill"
                ]
            )
        ]
    }

    static let allSymbols: [String] = catalog.flatMap(\.symbols)
}
