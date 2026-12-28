import SwiftUI
import UIKit

enum RecipeImageStorage {
    private static let folderName = "RecipeImages"
    private static let memoryCache = NSCache<NSString, UIImage>()

    private static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    private static var imagesDirectory: URL {
        documentsDirectory.appendingPathComponent(folderName, isDirectory: true)
    }

    static func resolveURL(for relativeOrAbsolutePath: String) -> URL {
        if relativeOrAbsolutePath.hasPrefix("/") {
            return URL(fileURLWithPath: relativeOrAbsolutePath)
        }
        return documentsDirectory.appendingPathComponent(relativeOrAbsolutePath)
    }

    static func fileName(for path: String) -> String {
        URL(fileURLWithPath: path).lastPathComponent
    }

    static func localRelativePath(for path: String) -> String {
        "\(folderName)/\(fileName(for: path))"
    }

    static func storageObjectPath(for path: String, householdID: UUID) -> String {
        "\(householdID.uuidString.lowercased())/\(fileName(for: path))"
    }

    static func fileExistsLocally(at path: String?) -> Bool {
        guard let path, !path.isEmpty else { return false }
        let fm = FileManager.default
        if fm.fileExists(atPath: resolveURL(for: path).path) {
            return true
        }
        let normalizedURL = resolveURL(for: localRelativePath(for: path))
        return fm.fileExists(atPath: normalizedURL.path)
    }

    static func readLocalJPEGData(at path: String?) -> Data? {
        guard let path, !path.isEmpty else { return nil }
        let directURL = resolveURL(for: path)
        if let data = try? Data(contentsOf: directURL) {
            return data
        }
        let normalizedURL = resolveURL(for: localRelativePath(for: path))
        return try? Data(contentsOf: normalizedURL)
    }

    @discardableResult
    static func cacheDownloadedData(_ data: Data, for path: String) -> UIImage? {
        guard !path.isEmpty, let image = UIImage(data: data) else { return nil }
        let name = fileName(for: path)
        guard !name.isEmpty else { return nil }

        let dir = imagesDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let normalized = localRelativePath(for: path)
        let fileURL = dir.appendingPathComponent(name)

        do {
            try data.write(to: fileURL, options: .atomic)
            memoryCache.setObject(image, forKey: path as NSString)
            memoryCache.setObject(image, forKey: normalized as NSString)
            return image
        } catch {
            return nil
        }
    }

    static func cleanupOrphanLocalFiles(keepingFileNames: Set<String>) {
        let fm = FileManager.default
        let dir = imagesDirectory
        guard let urls = try? fm.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: nil,
            options: [.skipsHiddenFiles]
        ) else {
            return
        }

        for url in urls {
            let name = url.lastPathComponent
            guard !keepingFileNames.contains(name) else { continue }
            let relative = "\(folderName)/\(name)"
            memoryCache.removeObject(forKey: relative as NSString)
            memoryCache.removeObject(forKey: url.path as NSString)
            try? fm.removeItem(at: url)
        }
    }

    static func saveImageData(_ data: Data, maxDimension: CGFloat = 1600, quality: CGFloat = 0.82) -> String? {
        guard let original = UIImage(data: data) else { return nil }
        let resized = downscale(original, maxDimension: maxDimension)
        guard let jpegData = resized.jpegData(compressionQuality: quality) else { return nil }

        let dir = imagesDirectory
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

        let fileName = "\(UUID().uuidString).jpg"
        let relativePath = "\(folderName)/\(fileName)"
        let fileURL = dir.appendingPathComponent(fileName)

        do {
            try jpegData.write(to: fileURL, options: .atomic)
            memoryCache.setObject(resized, forKey: relativePath as NSString)
            return relativePath
        } catch {
            return nil
        }
    }

    static func loadImage(at path: String?) -> UIImage? {
        guard let path, !path.isEmpty else { return nil }
        if let cached = memoryCache.object(forKey: path as NSString) {
            return cached
        }
        let normalized = localRelativePath(for: path)
        if normalized != path, let cached = memoryCache.object(forKey: normalized as NSString) {
            return cached
        }

        let directURL = resolveURL(for: path)
        if let image = UIImage(contentsOfFile: directURL.path) {
            memoryCache.setObject(image, forKey: path as NSString)
            return image
        }

        let normalizedURL = resolveURL(for: normalized)
        if normalizedURL != directURL, let image = UIImage(contentsOfFile: normalizedURL.path) {
            memoryCache.setObject(image, forKey: path as NSString)
            memoryCache.setObject(image, forKey: normalized as NSString)
            return image
        }
        return nil
    }

    static func deleteImage(at path: String?) {
        guard let path, !path.isEmpty else { return }
        let normalized = localRelativePath(for: path)
        memoryCache.removeObject(forKey: path as NSString)
        memoryCache.removeObject(forKey: normalized as NSString)
        try? FileManager.default.removeItem(at: resolveURL(for: path))
        if normalized != path {
            try? FileManager.default.removeItem(at: resolveURL(for: normalized))
        }
    }

    private static func downscale(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let longest = max(size.width, size.height)
        guard longest > maxDimension, longest > 0 else { return image }
        let scale = maxDimension / longest
        let targetSize = CGSize(width: size.width * scale, height: size.height * scale)
        let renderer = UIGraphicsImageRenderer(size: targetSize)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: targetSize))
        }
    }
}

struct RecipeImageView: View {
    let path: String?
    var contentMode: ContentMode = .fill

    var body: some View {
        if let uiImage = RecipeImageStorage.loadImage(at: path) {
            if contentMode == .fill {
                Color.clear
                    .overlay {
                        Image(uiImage: uiImage)
                            .resizable()
                            .scaledToFill()
                    }
                    .clipped()
            } else {
                Image(uiImage: uiImage)
                    .resizable()
                    .scaledToFit()
            }
        }
    }
}
