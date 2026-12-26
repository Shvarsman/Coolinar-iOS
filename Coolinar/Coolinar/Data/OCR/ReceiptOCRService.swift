import Foundation
import ImageIO
import UIKit
import Vision

enum ReceiptOCRError: LocalizedError {
    case invalidImage
    case noTextFound

    var errorDescription: String? {
        switch self {
        case .invalidImage:
            return "Не удалось прочитать изображение чека."
        case .noTextFound:
            return "На фото не удалось распознать текст. Попробуйте более чёткий снимок при хорошем освещении."
        }
    }
}

/// Полностью офлайн OCR-сервис для бумажных чеков на базе Apple Vision (`VNRecognizeTextRequest`).
enum ReceiptOCRService {
    static func recognizeText(from image: UIImage) async throws -> String {
        guard let cgImage = image.cgImage else {
            throw ReceiptOCRError.invalidImage
        }
        let orientation = cgImageOrientation(from: image.imageOrientation)

        return try await Task.detached(priority: .userInitiated) {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.recognitionLanguages = ["ru-RU", "be-BY", "en-US"]
            request.usesLanguageCorrection = true

            let handler = VNImageRequestHandler(cgImage: cgImage, orientation: orientation, options: [:])
            try handler.perform([request])

            let observations = request.results ?? []
            let lines = groupObservationsIntoLines(observations)
            guard !lines.isEmpty else {
                throw ReceiptOCRError.noTextFound
            }
            return lines.joined(separator: "\n")
        }.value
    }

    /// Группирует фрагменты распознанного текста по визуальным строкам (сверху вниз, слева направо),
    /// чтобы название товара слева и цена справа на чеке склеивались в одну строку.
    private static func groupObservationsIntoLines(_ observations: [VNRecognizedTextObservation]) -> [String] {
        struct Piece {
            let text: String
            let minX: CGFloat
            let midY: CGFloat
            let height: CGFloat
        }

        let pieces: [Piece] = observations.compactMap { obs in
            guard let text = obs.topCandidates(1).first?.string.trimmingCharacters(in: .whitespacesAndNewlines),
                  !text.isEmpty else {
                return nil
            }
            let box = obs.boundingBox
            return Piece(text: text, minX: box.minX, midY: box.midY, height: box.height)
        }
        .sorted { lhs, rhs in
            if abs(lhs.midY - rhs.midY) > 0.001 {
                return lhs.midY > rhs.midY // Vision Y идёт снизу вверх
            }
            return lhs.minX < rhs.minX
        }

        var rows: [[Piece]] = []
        for piece in pieces {
            if let lastIndex = rows.indices.last {
                let rowMidY = rows[lastIndex].reduce(0) { $0 + $1.midY } / CGFloat(rows[lastIndex].count)
                let avgHeight = (rows[lastIndex].reduce(0) { $0 + $1.height } / CGFloat(rows[lastIndex].count) + piece.height) / 2.0
                if abs(piece.midY - rowMidY) < max(0.012, avgHeight * 0.55) {
                    rows[lastIndex].append(piece)
                    continue
                }
            }
            rows.append([piece])
        }

        return rows.map { row in
            row.sorted { $0.minX < $1.minX }
                .map(\.text)
                .joined(separator: " ")
        }
    }

    private static func cgImageOrientation(from orientation: UIImage.Orientation) -> CGImagePropertyOrientation {
        switch orientation {
        case .up: return .up
        case .down: return .down
        case .left: return .left
        case .right: return .right
        case .upMirrored: return .upMirrored
        case .downMirrored: return .downMirrored
        case .leftMirrored: return .leftMirrored
        case .rightMirrored: return .rightMirrored
        @unknown default: return .up
        }
    }
}
