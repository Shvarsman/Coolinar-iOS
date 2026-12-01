import SwiftUI
import UIKit

enum RecipeImageStorage {
    private static let folderName = "RecipeImages"
    private static let memoryCache = NSCache<NSString, UIImage>()

    private static var documentsDirectory: URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    static func resolveURL(for relativeOrAbsolutePath: String) -> URL {
        if relativeOrAbsolutePath.hasPrefix("/") {
            return URL(fileURLWithPath: relativeOrAbsolutePath)
        }
        return documentsDirectory.appendingPathComponent(relativeOrAbsolutePath)
    }

    static func saveImageData(_ data: Data, maxDimension: CGFloat = 1600, quality: CGFloat = 0.82) -> String? {
        guard let original = UIImage(data: data) else { return nil }
        let resized = downscale(original, maxDimension: maxDimension)
        guard let jpegData = resized.jpegData(compressionQuality: quality) else { return nil }

        let dir = documentsDirectory.appendingPathComponent(folderName, isDirectory: true)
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
        let url = resolveURL(for: path)
        guard let image = UIImage(contentsOfFile: url.path) else { return nil }
        memoryCache.setObject(image, forKey: path as NSString)
        return image
    }

    static func deleteImage(at path: String?) {
        guard let path, !path.isEmpty else { return }
        memoryCache.removeObject(forKey: path as NSString)
        let url = resolveURL(for: path)
        try? FileManager.default.removeItem(at: url)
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
            Image(uiImage: uiImage)
                .resizable()
                .aspectRatio(contentMode: contentMode)
        }
    }
}
