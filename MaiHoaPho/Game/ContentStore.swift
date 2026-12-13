//
//  ContentStore.swift
//  MaiHoaPho
//
//  Where the content (catalog + game files) comes from.
//
//  1. Bundled:  catalog.json + game files shipped inside the app.
//  2. Remote:   catalog.json + files/<name> on GitHub Pages (remoteBaseURL).
//               Only files that are NOT in the app bundle and NOT already
//               downloaded are fetched. Downloaded files are kept in
//               Application Support/MaiHoaPhoContent and work offline.
//
//  Activation rule (keeps the current session stable):
//  a newer remote catalog is downloaded in the background and becomes active
//  at the NEXT app launch, and only if every file it lists is available.
//
//  Publishing new content: see README in the content repository.
//  Books must only be APPENDED to "books" (the selected book is stored by index).
//

import Foundation

final class ContentStore {

    static let shared = ContentStore()

    // GitHub Pages site of the content repository (must end with "/")
    static let remoteBaseURL = URL(string: "https://appdev1307.github.io/maihoapho-content/")!

    // Active catalog for this session (never changes while the app runs)
    let catalog: Catalog

    private static let fileManager = FileManager.default

    private static var contentDirectory: URL {
        let base = fileManager.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("MaiHoaPhoContent", isDirectory: true)
    }

    private static var filesDirectory: URL {
        return contentDirectory.appendingPathComponent("files", isDirectory: true)
    }

    private static var cachedCatalogURL: URL {
        return contentDirectory.appendingPathComponent("catalog.json")
    }

    private var isUpdating = false

    private init() {
        catalog = ContentStore.loadActiveCatalog()
    }

    // MARK: - Files

    // Full path of a content file: app bundle first, then downloaded files
    static func url(forPart file: String) -> URL? {
        if let bundled = Bundle.main.url(forResource: file, withExtension: nil) {
            return bundled
        }
        let downloaded = filesDirectory.appendingPathComponent(file)
        return fileManager.fileExists(atPath: downloaded.path) ? downloaded : nil
    }

    static func isAvailable(_ file: String) -> Bool {
        return url(forPart: file) != nil
    }

    // MARK: - Catalog loading

    private static func decodeCatalog(at url: URL) -> Catalog? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        do {
            return try JSONDecoder().decode(Catalog.self, from: data)
        } catch {
            print("MaiHoaPho - catalog decode failed (\(url.lastPathComponent)): \(error)")
            return nil
        }
    }

    private static func loadActiveCatalog() -> Catalog {
        guard let bundledURL = Bundle.main.url(forResource: "catalog", withExtension: "json"),
              let bundled = decodeCatalog(at: bundledURL) else {
            // catalog.json missing from "Copy Bundle Resources" -> build setup error
            fatalError("MaiHoaPho - catalog.json is missing in the app bundle")
        }

        // Use the downloaded catalog only if it is newer and complete
        if let cached = decodeCatalog(at: cachedCatalogURL),
           cached.version > bundled.version,
           !cached.books.isEmpty,
           cached.allFiles.allSatisfy({ isAvailable($0) }) {
            print("MaiHoaPho - using downloaded catalog v\(cached.version)")
            return cached
        }

        print("MaiHoaPho - using bundled catalog v\(bundled.version)")
        return bundled
    }

    // MARK: - Remote update

    // Call once at launch. Network errors are ignored (tried again next launch).
    func checkForUpdates() {
        guard !isUpdating else { return }
        isUpdating = true
        let activeVersion = catalog.version

        Task.detached(priority: .background) {
            await ContentStore.updateFromRemote(activeVersion: activeVersion)
            ContentStore.shared.isUpdating = false
        }
    }

    private static func updateFromRemote(activeVersion: Int) async {
        let catalogURL = remoteBaseURL.appendingPathComponent("catalog.json")

        do {
            var request = URLRequest(url: catalogURL)
            request.cachePolicy = .reloadIgnoringLocalCacheData
            let (data, response) = try await URLSession.shared.data(for: request)
            guard (response as? HTTPURLResponse)?.statusCode == 200 else { return }

            let remote = try JSONDecoder().decode(Catalog.self, from: data)

            // Already active, or already downloaded and waiting for next launch
            let cachedVersion = decodeCatalog(at: cachedCatalogURL)?.version ?? 0
            guard remote.version > activeVersion, remote.version > cachedVersion else { return }

            try fileManager.createDirectory(at: filesDirectory, withIntermediateDirectories: true)

            // Only content that is not in the app and not downloaded yet
            let missing = Set(remote.allFiles.filter { !isAvailable($0) })
            for file in missing {
                try await download(file: file)
            }

            // Everything is in place -> store the catalog, active from next launch
            try data.write(to: cachedCatalogURL, options: .atomic)
            print("MaiHoaPho - catalog v\(remote.version) downloaded (\(missing.count) new files), active at next launch")
        } catch {
            print("MaiHoaPho - content update skipped: \(error.localizedDescription)")
        }
    }

    private static func download(file: String) async throws {
        // Only plain file names are accepted (no paths)
        guard !file.isEmpty, !file.contains("/"), !file.contains("..") else {
            throw URLError(.badURL)
        }

        let url = remoteBaseURL.appendingPathComponent("files").appendingPathComponent(file)
        var request = URLRequest(url: url)
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200 else {
            throw URLError(.badServerResponse)
        }

        // Same format as bundled files: must contain "Start" and "End"
        guard let text = String(data: data, encoding: .utf8),
              text.contains("Start"), text.contains("End") else {
            throw URLError(.cannotParseResponse)
        }

        try data.write(to: filesDirectory.appendingPathComponent(file), options: .atomic)
    }
}
