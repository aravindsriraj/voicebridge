import SwiftUI

/// A personal picture tile: a label, a group, and a picture. The picture is drawn by Gemini in the
/// built-in style (only with cloud on, and only when the user taps Make picture), or is the user's own photo.
struct AddTileView: View {
    @ObservedObject var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @AppStorage("cloudSuggestions") private var cloud = false
    @State private var label = ""
    @State private var group = TileCatalog.myGroup
    @State private var photo: UIImage?
    @State private var drawn: UIImage?
    @State private var drawing = false
    @State private var error = ""
    @State private var picking: ContentView.PhotoSource?
    @FocusState private var nameFocused: Bool

    private var trimmed: String { label.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name, like “Bruno” or “my mug”", text: $label)
                        .focused($nameFocused)
                    Picker("Group", selection: $group) {
                        ForEach(TileCatalog.groups, id: \.self) { Text($0) }
                    }
                }
                Section {
                    HStack(spacing: 16) {
                        preview
                        VStack(alignment: .leading, spacing: 8) {
                            Button("Take a photo", systemImage: "camera") { picking = .camera }
                            Button("Choose a photo", systemImage: "photo") { picking = .library }
                        }
                    }
                } footer: {
                    Text("Optional. A photo of the real thing (your dog, your mug) makes the picture yours.")
                }
                if cloud {
                    Section {
                        Button(drawn == nil ? "Make picture" : "Try again", systemImage: "wand.and.stars") { Task { await draw() } }
                            .disabled(trimmed.isEmpty || drawing)
                        if drawn != nil, photo != nil {
                            Button("Use my photo instead", systemImage: "photo") { drawn = nil }
                        }
                    } footer: {
                        Text("Make picture sends the name\(photo == nil ? "" : " and this photo") to Google's Gemini to draw it. "
                             + "The picture is then kept on this iPhone and works offline.")
                    }
                }
                if !cloud {
                    Text("To have Gemini draw the picture in the same style as the others, choose Balanced or Best quality in Settings. Without it, your photo or the name is used.")
                        .font(.footnote).foregroundStyle(Theme.inkSoft)
                }
                if !error.isEmpty {
                    Text(error).font(.footnote).foregroundStyle(Theme.rust)
                }
            }
            .onAppear { nameFocused = true }
            .navigationTitle("New picture tile")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Cancel") { dismiss() } }
                ToolbarItem(placement: .confirmationAction) { Button("Save") { save() }.disabled(trimmed.isEmpty || drawing) }
            }
            .fullScreenCover(item: $picking) { source in
                CameraView(library: source == .library) { image in photo = image; drawn = nil }.ignoresSafeArea()
            }
        }
    }

    @ViewBuilder private var preview: some View {
        let image = drawn ?? photo.map { TileArt.square($0, side: 256) }
        ZStack {
            RoundedRectangle(cornerRadius: 14, style: .continuous).fill(Theme.mist)
            if drawing {
                ProgressView()
            } else if let image {
                Image(uiImage: image).resizable().scaledToFit().clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
            } else {
                Text(trimmed.isEmpty ? "?" : trimmed).font(.headline).foregroundStyle(Theme.ink).multilineTextAlignment(.center).padding(6)
            }
        }
        .frame(width: 96, height: 96)
        .accessibilityHidden(true)
    }

    private func draw() async {
        drawing = true; error = ""
        defer { drawing = false }
        do {
            drawn = try await TileArt.make(label: trimmed, photo: photo, config: model.configStore.config)
        } catch TileArt.Failure.busy {
            error = "Gemini is busy right now. Try again in a minute, or save with \(photo == nil ? "a plain tile" : "your photo")."
        } catch {
            self.error = "Couldn't draw that picture. Try again, or save with \(photo == nil ? "a plain tile" : "your photo")."
        }
    }

    private func save() {
        let image = drawn ?? photo.map { TileArt.square($0) } ?? Self.plain(trimmed)
        do {
            try model.addTile(label: trimmed, group: group, image: image)
            dismiss()
        } catch {
            self.error = "Couldn't save the tile."
        }
    }

    /// No photo, no cloud: a plain coloured tile with the name.
    static func plain(_ label: String) -> UIImage {
        let side: CGFloat = 256
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: .pixels).image { ctx in
            UIColor(red: 1, green: 0.95, blue: 0.86, alpha: 1).setFill()
            ctx.fill(CGRect(x: 0, y: 0, width: side, height: side))
            let font = UIFont.systemFont(ofSize: 44, weight: .semibold)
            let style = NSMutableParagraphStyle(); style.alignment = .center
            let attrs: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor(red: 0.11, green: 0.14, blue: 0.25, alpha: 1), .paragraphStyle: style]
            let rect = CGRect(x: 12, y: side / 2 - 60, width: side - 24, height: 120)
            (label as NSString).draw(with: rect, options: [.usesLineFragmentOrigin, .truncatesLastVisibleLine], attributes: attrs, context: nil)
        }
    }
}
