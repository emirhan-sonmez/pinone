import Foundation

struct PartDiskCache: Sendable {
    let directory: URL

    private var partsDirectory: URL { directory.appendingPathComponent("parts", isDirectory: true) }
    private var indexURL: URL { directory.appendingPathComponent("index.json") }
    private var etagURL: URL { directory.appendingPathComponent("index.etag") }

    static func isValidIdentifier(_ id: String) -> Bool {
        guard !id.isEmpty, id.count <= 64, id.first != "-" else { return false }
        return id.unicodeScalars.allSatisfy { scalar in
            let value = scalar.value
            return (value >= 97 && value <= 122) || (value >= 48 && value <= 57) || value == 45
        }
    }

    func loadIndex() -> Data? {
        try? Data(contentsOf: indexURL)
    }

    func loadETag() -> String? {
        guard let data = try? Data(contentsOf: etagURL) else { return nil }
        let value = String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }

    func saveIndex(_ data: Data, etag: String?) {
        ensure(directory)
        try? data.write(to: indexURL, options: .atomic)
        if let etag {
            try? Data(etag.utf8).write(to: etagURL, options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: etagURL)
        }
    }

    func loadPart(id: String) -> Data? {
        guard Self.isValidIdentifier(id) else { return nil }
        return try? Data(contentsOf: partURL(id))
    }

    func rev(of id: String) -> String? {
        guard Self.isValidIdentifier(id), let data = try? Data(contentsOf: revURL(id)) else { return nil }
        return String(decoding: data, as: UTF8.self)
    }

    func savePart(id: String, data: Data, rev: String?) {
        guard Self.isValidIdentifier(id) else { return }
        ensure(partsDirectory)
        try? data.write(to: partURL(id), options: .atomic)
        if let rev {
            try? Data(rev.utf8).write(to: revURL(id), options: .atomic)
        } else {
            try? FileManager.default.removeItem(at: revURL(id))
        }
    }

    func cachedIds() -> [String] {
        let names = (try? FileManager.default.contentsOfDirectory(atPath: partsDirectory.path)) ?? []
        return names.compactMap { name in
            guard name.hasSuffix(".json") else { return nil }
            let id = String(name.dropLast(5))
            return Self.isValidIdentifier(id) ? id : nil
        }
    }

    func prune(keeping revs: [String: String]) {
        for id in cachedIds() where revs[id] == nil || rev(of: id) != revs[id] {
            try? FileManager.default.removeItem(at: partURL(id))
            try? FileManager.default.removeItem(at: revURL(id))
        }
    }

    private func partURL(_ id: String) -> URL {
        partsDirectory.appendingPathComponent("\(id).json")
    }

    private func revURL(_ id: String) -> URL {
        partsDirectory.appendingPathComponent("\(id).rev")
    }

    private func ensure(_ url: URL) {
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }
}
