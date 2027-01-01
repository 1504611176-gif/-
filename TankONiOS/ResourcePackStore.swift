import Foundation
import UIKit
import ZIPFoundation

struct ImportedPackSummary {
    let textures: Int
    let audio: Int
    let levels: Int
}

enum ResourcePackStore {
    private static let folderName = "ImportedTankResources"

    static var rootURL: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
            .appendingPathComponent(folderName, isDirectory: true)
    }

    static var isImported: Bool {
        FileManager.default.fileExists(
            atPath: rootURL.appendingPathComponent("manifest.json").path
        )
    }

    static func importPack(from sourceURL: URL) throws -> ImportedPackSummary {
        let hasAccess = sourceURL.startAccessingSecurityScopedResource()
        defer {
            if hasAccess { sourceURL.stopAccessingSecurityScopedResource() }
        }

        let fm = FileManager.default
        let staging = fm.temporaryDirectory.appendingPathComponent(
            "TankImport-\(UUID().uuidString)", isDirectory: true
        )
        try fm.createDirectory(at: staging, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: staging) }

        guard let archive = Archive(url: sourceURL, accessMode: .read) else {
            throw ImportError.invalidArchive
        }

        let stagingPath = staging.standardizedFileURL.path + "/"
        var extracted = 0
        for entry in archive {
            guard entry.type == .file else { continue }
            let destination = staging.appendingPathComponent(entry.path).standardizedFileURL
            guard destination.path.hasPrefix(stagingPath) else {
                throw ImportError.unsafeArchive
            }
            try fm.createDirectory(
                at: destination.deletingLastPathComponent(),
                withIntermediateDirectories: true
            )
            _ = try archive.extract(entry, to: destination)
            extracted += 1
        }

        guard extracted > 0,
              fm.fileExists(atPath: staging.appendingPathComponent("manifest.json").path),
              fm.fileExists(atPath: staging.appendingPathComponent("Resources/Textures").path)
        else {
            throw ImportError.missingResources
        }

        let manifestURL = staging.appendingPathComponent("manifest.json")
        let manifestData = try Data(contentsOf: manifestURL)
        let manifest = (try? JSONSerialization.jsonObject(with: manifestData)) as? [String: Any] ?? [:]

        let textureCount = countFiles(in: staging.appendingPathComponent("Resources/Textures"))
        let audioCount = countFiles(in: staging.appendingPathComponent("Resources/Audio"))
        let levelCount = countFiles(in: staging.appendingPathComponent("Resources/Levels"))

        let finalURL = rootURL
        let backupURL = fm.temporaryDirectory.appendingPathComponent("TankImportBackup-\(UUID().uuidString)")
        if fm.fileExists(atPath: finalURL.path) {
            try fm.moveItem(at: finalURL, to: backupURL)
        }
        do {
            try fm.moveItem(at: staging, to: finalURL)
            try? fm.removeItem(at: backupURL)
        } catch {
            if fm.fileExists(atPath: backupURL.path) {
                try? fm.moveItem(at: backupURL, to: finalURL)
            }
            throw error
        }

        return ImportedPackSummary(
            textures: (manifest["textures"] as? Int) ?? textureCount,
            audio: (manifest["audio"] as? Int) ?? audioCount,
            levels: (manifest["levels"] as? Int) ?? levelCount
        )
    }

    static func image(named name: String) -> UIImage? {
        let url = rootURL
            .appendingPathComponent("Resources/Textures", isDirectory: true)
            .appendingPathComponent(name)
        let candidates = [url, url.appendingPathExtension("png")]
        for candidate in candidates {
            if let image = UIImage(contentsOfFile: candidate.path) { return image }
        }
        return nil
    }

    private static func countFiles(in directory: URL) -> Int {
        guard let enumerator = FileManager.default.enumerator(
            at: directory, includingPropertiesForKeys: [.isRegularFileKey]
        ) else { return 0 }
        return enumerator.compactMap { $0 as? URL }.filter {
            (try? $0.resourceValues(forKeys: [.isRegularFileKey]).isRegularFile) == true
        }.count
    }

    enum ImportError: LocalizedError {
        case invalidArchive, unsafeArchive, missingResources

        var errorDescription: String? {
            switch self {
            case .invalidArchive: return "无法打开文件。请选取 TankONiOS_Resources.img。"
            case .unsafeArchive: return "资源包包含无效路径，已停止导入。"
            case .missingResources: return "资源包内容不完整，找不到 manifest.json 或贴图目录。"
            }
        }
    }
}
