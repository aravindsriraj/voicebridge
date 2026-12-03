import FirebaseAILogic
import UIKit
import VoicebridgeCore

/// Pictures for personal tiles, kept in Application Support/tiles/<id>.png. On this iPhone only: never synced.
enum TileFiles {
    private static let dir = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("tiles", isDirectory: true)
    static func url(for id: String) -> URL { dir.appendingPathComponent("\(id).png") }
    static func save(_ image: UIImage, id: String) throws {
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        guard let png = image.pngData() else { throw CocoaError(.fileWriteUnknown) }
        try png.write(to: url(for: id), options: .atomic)
    }
    static func load(_ id: String) -> UIImage? { UIImage(contentsOfFile: url(for: id).path) }
    static func remove(_ id: String) { try? FileManager.default.removeItem(at: url(for: id)) }
}

enum TileArt {
    enum Failure: Error { case noImage, busy }

    /// Draws a tile in the built-in style with Gemini (cloud only; made once, then kept on the iPhone).
    /// With a photo, its main subject is redrawn in that style.
    static func make(label: String, photo: UIImage?, config: AppConfig) async throws -> UIImage {
        let ai = FirebaseAI.firebaseAI(backend: .agentPlatform(location: "global"), useLimitedUseAppCheckTokens: true)
        let model = ai.generativeModel(
            modelName: config.imageModel,
            generationConfig: GenerationConfig(responseModalities: [.image], imageConfig: ImageConfig(aspectRatio: .square1x1)))
        let prompt = TileCatalog.style + label
        let response: GenerateContentResponse
        do {
            if let jpeg = photo?.scaled(maxSide: 1024).jpegData(compressionQuality: 0.85) {
                response = try await model.generateContent(
                    "Redraw the main subject of this photo as follows. " + prompt, InlineDataPart(data: jpeg, mimeType: "image/jpeg"))
            } else {
                response = try await model.generateContent(prompt)
            }
        } catch {
            throw String(describing: error).contains("429") ? Failure.busy : error
        }
        guard let part = response.inlineDataParts.first(where: { $0.mimeType.hasPrefix("image/") }),
              let image = UIImage(data: part.data) else { throw Failure.noImage }
        return image.scaled(maxSide: 256)
    }

    /// The no-cloud tile: the photo itself, centre-cropped square.
    static func square(_ photo: UIImage, side: CGFloat = 512) -> UIImage {
        let s = min(photo.size.width, photo.size.height)
        let k = side / s
        let target = CGSize(width: side, height: side)
        return UIGraphicsImageRenderer(size: target, format: .pixels).image { _ in
            photo.draw(in: CGRect(x: -(photo.size.width - s) / 2 * k, y: -(photo.size.height - s) / 2 * k,
                                  width: photo.size.width * k, height: photo.size.height * k))
        }
    }
}
