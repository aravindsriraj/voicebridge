import FirebaseAILogic
import UIKit
import Vision
import VoicebridgeCore

/// Look: a photo read once into text that shapes suggestions. Kept in memory only, never stored or synced.
struct LookScene {
    var text: String
    var via: Source
    var at: Date
    var thumb: UIImage
}

enum Look {
    /// Photos older than this stop shaping suggestions.
    static let ttl: TimeInterval = 10 * 60
    private static let describe =
        "List what's here that someone might want to talk about: written text (menu items, labels, signs) and key objects. Under 60 words. Plain text, no preamble."

    /// Text is read on this iPhone (Vision). Only if that finds almost nothing and the user allowed the
    /// cloud does the photo itself go to Gemini, for a description of the scene.
    static func read(_ image: UIImage, cloudAllowed: Bool, config: AppConfig) async -> LookScene? {
        let small = image.scaled(maxSide: 1024)
        let thumb = image.scaled(maxSide: 120)
        let onDevice = await recognizeText(small)
        if onDevice.count >= 20 || !cloudAllowed {
            return onDevice.isEmpty ? nil : LookScene(text: onDevice, via: .onDevice, at: .now, thumb: thumb)
        }
        guard let jpeg = small.jpegData(compressionQuality: 0.85) else { return nil }
        let ai = FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global"), useLimitedUseAppCheckTokens: true)
        let model = ai.generativeModel(modelName: config.cloudModel)
        guard let text = try? await model.generateContent(describe, InlineDataPart(data: jpeg, mimeType: "image/jpeg")).text?
            .trimmingCharacters(in: .whitespacesAndNewlines), !text.isEmpty
        else { return onDevice.isEmpty ? nil : LookScene(text: onDevice, via: .onDevice, at: .now, thumb: thumb) }
        return LookScene(text: text, via: .cloud, at: .now, thumb: thumb)
    }

    /// On-device text recognition, lines joined, capped like other prompt fields.
    private static func recognizeText(_ image: UIImage) async -> String {
        guard let cg = image.cgImage else { return "" }
        let orientation = image.cgOrientation
        return await Task.detached {
            let request = VNRecognizeTextRequest()
            request.recognitionLevel = .accurate
            request.usesLanguageCorrection = true
            try? VNImageRequestHandler(cgImage: cg, orientation: orientation).perform([request])
            let lines = (request.results ?? []).compactMap { $0.topCandidates(1).first?.string }
            return String(lines.joined(separator: ", ").prefix(400))
        }.value
    }
}

extension UIGraphicsImageRendererFormat {
    /// One point = one pixel: sizes given are pixel sizes (the default would multiply by the screen scale, 3x).
    static var pixels: UIGraphicsImageRendererFormat { let f = UIGraphicsImageRendererFormat(); f.scale = 1; return f }
}

extension UIImage {
    func scaled(maxSide: CGFloat) -> UIImage {
        let k = min(1, maxSide / max(size.width, size.height))
        guard k < 1 else { return self }
        let target = CGSize(width: size.width * k, height: size.height * k)
        return UIGraphicsImageRenderer(size: target, format: .pixels).image { _ in draw(in: CGRect(origin: .zero, size: target)) }
    }

    var cgOrientation: CGImagePropertyOrientation {
        switch imageOrientation {
        case .up: .up
        case .down: .down
        case .left: .left
        case .right: .right
        case .upMirrored: .upMirrored
        case .downMirrored: .downMirrored
        case .leftMirrored: .leftMirrored
        case .rightMirrored: .rightMirrored
        @unknown default: .up
        }
    }
}
