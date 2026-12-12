import Foundation

public struct PolicyDiffLine: Sendable, Hashable, Identifiable {
    public enum Kind: Sendable, Hashable {
        case context
        case added
        case removed
    }

    public let id: Int
    public let kind: Kind
    public let oldLineNumber: Int?
    public let newLineNumber: Int?
    public let text: String

    public init(id: Int, kind: Kind, oldLineNumber: Int?, newLineNumber: Int?, text: String) {
        self.id = id
        self.kind = kind
        self.oldLineNumber = oldLineNumber
        self.newLineNumber = newLineNumber
        self.text = text
    }
}

public struct PolicyDiffResult: Sendable, Hashable {
    public let lines: [PolicyDiffLine]
    public let addedCount: Int
    public let removedCount: Int

    public var hasChanges: Bool {
        addedCount > 0 || removedCount > 0
    }

    public init(lines: [PolicyDiffLine], addedCount: Int, removedCount: Int) {
        self.lines = lines
        self.addedCount = addedCount
        self.removedCount = removedCount
    }
}

/// Computes a clean line-by-line diff for HuJSON ACL policies using Swift's CollectionDifference.
public enum PolicyDiffEngine {
    public static func diff(old oldText: String, new newText: String) -> PolicyDiffResult {
        let oldLines = splitLines(oldText)
        let newLines = splitLines(newText)

        let collectionDiff = newLines.difference(from: oldLines)
        var removedOffsets = Set<Int>()
        var insertedOffsets = Set<Int>()

        for change in collectionDiff {
            switch change {
            case .remove(let offset, _, _):
                removedOffsets.insert(offset)
            case .insert(let offset, _, _):
                insertedOffsets.insert(offset)
            }
        }

        var result: [PolicyDiffLine] = []
        var oldIdx = 0
        var newIdx = 0
        var idCounter = 0
        var addedCount = 0
        var removedCount = 0

        while oldIdx < oldLines.count || newIdx < newLines.count {
            if oldIdx < oldLines.count, removedOffsets.contains(oldIdx) {
                result.append(PolicyDiffLine(
                    id: idCounter,
                    kind: .removed,
                    oldLineNumber: oldIdx + 1,
                    newLineNumber: nil,
                    text: oldLines[oldIdx]
                ))
                idCounter += 1
                oldIdx += 1
                removedCount += 1
            } else if newIdx < newLines.count, insertedOffsets.contains(newIdx) {
                result.append(PolicyDiffLine(
                    id: idCounter,
                    kind: .added,
                    oldLineNumber: nil,
                    newLineNumber: newIdx + 1,
                    text: newLines[newIdx]
                ))
                idCounter += 1
                newIdx += 1
                addedCount += 1
            } else if oldIdx < oldLines.count && newIdx < newLines.count {
                result.append(PolicyDiffLine(
                    id: idCounter,
                    kind: .context,
                    oldLineNumber: oldIdx + 1,
                    newLineNumber: newIdx + 1,
                    text: newLines[newIdx]
                ))
                idCounter += 1
                oldIdx += 1
                newIdx += 1
            } else if oldIdx < oldLines.count {
                result.append(PolicyDiffLine(
                    id: idCounter,
                    kind: .removed,
                    oldLineNumber: oldIdx + 1,
                    newLineNumber: nil,
                    text: oldLines[oldIdx]
                ))
                idCounter += 1
                oldIdx += 1
                removedCount += 1
            } else if newIdx < newLines.count {
                result.append(PolicyDiffLine(
                    id: idCounter,
                    kind: .added,
                    oldLineNumber: nil,
                    newLineNumber: newIdx + 1,
                    text: newLines[newIdx]
                ))
                idCounter += 1
                newIdx += 1
                addedCount += 1
            }
        }

        return PolicyDiffResult(lines: result, addedCount: addedCount, removedCount: removedCount)
    }

    private static func splitLines(_ text: String) -> [String] {
        guard !text.isEmpty else { return [] }
        return text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .split(separator: "\n", omittingEmptySubsequences: false)
            .map(String.init)
    }
}
