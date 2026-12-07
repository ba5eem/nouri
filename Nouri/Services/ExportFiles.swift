import Foundation

/// Where exported files live: a private folder Nouri owns, protected while the phone is locked,
/// emptied on "Erase everything" and at launch so old copies of your history don't linger (#24).
enum ExportFiles {
    static var directory: URL {
        FileManager.default.temporaryDirectory.appendingPathComponent("Exports", isDirectory: true)
    }

    /// Writes data to a fresh, unique folder, keeping a readable file name for sharing.
    static func write(_ data: Data, named name: String) throws -> URL {
        let folder = directory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let url = folder.appendingPathComponent(name)
        try data.write(to: url, options: [.atomic, .completeFileProtection])
        return url
    }

    /// Removes every exported file. Returns false if something couldn't be removed.
    @discardableResult
    static func removeAll() -> Bool {
        let fm = FileManager.default
        guard fm.fileExists(atPath: directory.path) else { return true }
        do {
            try fm.removeItem(at: directory)
            return true
        } catch {
            return false
        }
    }
}
