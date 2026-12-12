import Foundation
import Testing
@testable import HeadscaleKit

@Suite("Node Icon System & Icon Pack Parser Tests")
struct NodeIconTests {

    @Test("IconPackParser decodes ginibond tubiao.json schema with BOM, CRLF, trailing commas, and deduplication")
    func parseTubiaoJSONSchema() throws {
        let raw = "\u{FEFF}" + """
        {
          "name": "ginibond",
          "description": "图标按照机场名或群名命名，按照A-Z排列，方便查找。",
          "icons": [
            {"name": "1NEXITALLY", "url": "https://raw.githubusercontent.com/ginibond/ginibond/main/Icons/airport/1NEXITALLY.png"},
            {"name": "1NEXITALLY", "url": "https://raw.githubusercontent.com/ginibond/ginibond/main/Icons/airport/1NEXITALLY.png"},
            {"name": "Dler", "url": "https://raw.githubusercontent.com/ginibond/ginibond/main/Icons/airport/Dler.png"},
            {"name": "BadScheme", "url": "ftp://example.com/nope.png"},
            {"name": "", "url": "https://example.com/icons/CustomNode.png"},
          ]
        }
        """
        let pack = try IconPackParser.parse(
            data: Data(raw.utf8),
            sourceURL: "https://raw.githubusercontent.com/ginibond/ginibond/main/Icons/airport/tubiao.json"
        )

        #expect(pack.name == "ginibond")
        #expect(pack.description?.contains("A-Z") == true)
        #expect(pack.icons.count == 3)
        #expect(pack.icons[0].name == "1NEXITALLY")
        #expect(pack.icons[1].name == "Dler")
        #expect(pack.icons[2].name == "CustomNode")
    }

    @Test("IconPackParser throws emptyPack when no valid http(s) icons exist")
    func parseEmptyIconsThrows() {
        let raw = #"{"name":"empty","icons":[{"name":"x","url":"not-a-url"}]}"#
        #expect(throws: IconPackError.emptyPack) {
            _ = try IconPackParser.parse(data: Data(raw.utf8))
        }
    }

    @Test("SmartNodeIconResolver matches Apple ecosystem, Windows, Linux distros, Android, routers & proxy tools")
    func smartNodeMatching() {
        let macMini = HSNode(id: "12", name: "macmini", givenName: "macmini", enrichment: HSNodeEnrichment(os: "macOS"))
        #expect(SmartNodeIconResolver.defaultPreset(for: macMini) == .appleMacMini)
        #expect(SmartNodeIconResolver.defaultSymbol(for: macMini).symbolName == "macmini")

        let router = HSNode(id: "7", name: "router-itself", givenName: "router-itself", enrichment: HSNodeEnrichment(os: "linux", distroName: "alpine"))
        #expect(SmartNodeIconResolver.defaultPreset(for: router) == .router)

        let ubuntu = HSNode(id: "8", name: "web-01", givenName: "web-01", enrichment: HSNodeEnrichment(os: "linux", distroName: "ubuntu"))
        #expect(SmartNodeIconResolver.defaultPreset(for: ubuntu) == .ubuntu)

        let alpine = HSNode(id: "9", name: "edge-box", givenName: "edge-box", enrichment: HSNodeEnrichment(os: "linux", distroName: "alpine"))
        #expect(SmartNodeIconResolver.defaultPreset(for: alpine) == .alpine)

        let android = HSNode(id: "10", name: "pixel-9", givenName: "pixel-9", enrichment: HSNodeEnrichment(os: "android"))
        #expect(SmartNodeIconResolver.defaultPreset(for: android) == .android)

        let surge = HSNode(id: "42", name: "surge-mac-6", givenName: "surge-mac-6", enrichment: HSNodeEnrichment(os: "macOS"))
        #expect(SmartNodeIconResolver.defaultPreset(for: surge) == .surge)

        let egern = HSNode(id: "44", name: "egern-1", givenName: "egern-1", enrichment: HSNodeEnrichment(os: "iOS"))
        #expect(SmartNodeIconResolver.defaultPreset(for: egern) == .egern)

        let loon = HSNode(id: "43", name: "loon-mac", givenName: "loon-mac", enrichment: HSNodeEnrichment(os: "macOS"))
        #expect(SmartNodeIconResolver.defaultPreset(for: loon) == .loon)

        let win = HSNode(id: "30", name: "hdnb2-itd-d0177", givenName: "hdnb2-itd-d0177", enrichment: HSNodeEnrichment(os: "windows"))
        #expect(SmartNodeIconResolver.defaultPreset(for: win) == .windows)
    }

    @Test("SmartNodeIconResolver extracts sibling family prefix for batch icon assignment")
    func siblingPrefixExtraction() {
        #expect(SmartNodeIconResolver.siblingPrefix(for: "egern-1") == "egern")
        #expect(SmartNodeIconResolver.siblingPrefix(for: "surge-mac-6") == "surge-mac")
        #expect(SmartNodeIconResolver.siblingPrefix(for: "egern") == "egern")
    }

    @Test("NodeIconStore persists SF Symbol bindings, remote image bindings, and imported icon packs")
    func persistenceRoundTrip() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("tailmesh-icon-tests-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let store = NodeIconStore(directoryURL: tempDir)
        let serverID = UUID()
        let packID = UUID()

        let bindings: [String: NodeIconAssignment] = [
            NodeIconStore.bindingKey(serverID: serverID, nodeID: "12"): .sfSymbol(name: "macmini.fill", tint: .indigo),
            NodeIconStore.bindingKey(serverID: serverID, nodeID: "30"): .preset(.windows),
            NodeIconStore.bindingKey(serverID: serverID, nodeID: "7"): .remoteImage(
                url: "https://example.com/router.png",
                label: "Router",
                packID: packID
            )
        ]
        store.saveBindings(bindings)
        let loadedBindings = store.loadBindings()
        #expect(loadedBindings == bindings)

        let pack = ImportedIconPack(
            id: packID,
            name: "ginibond",
            description: "test pack",
            sourceURL: "https://example.com/tubiao.json",
            icons: [IconPackEntry(name: "Dler", url: "https://example.com/Dler.png")]
        )
        store.savePacks([pack])
        let loadedPacks = store.loadPacks()
        #expect(loadedPacks.count == 1)
        #expect(loadedPacks.first?.name == "ginibond")
        #expect(loadedPacks.first?.icons.first?.name == "Dler")
    }
}
