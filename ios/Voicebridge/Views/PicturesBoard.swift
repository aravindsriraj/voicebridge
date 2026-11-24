import SwiftUI

/// Pictures mode: the tapped strip and the grid. Suggestions are shown by ContentView above the grid,
/// exactly as for typing.
struct TappedStrip: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 8) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(Array(model.tapped.enumerated()), id: \.offset) { i, tile in
                        Button { model.removeTapped(at: i) } label: {
                            TileFace(tile: tile, size: 44, showLabel: false)
                        }
                        .accessibilityLabel("Remove \(tile.label)")
                    }
                }
            }
            Button { model.clearTapped() } label: {
                Image(systemName: "xmark.circle.fill").font(.title2).foregroundStyle(Theme.inkSoft).frame(width: 44, height: 44)
            }
            .accessibilityLabel("Clear pictures")
        }
    }
}

struct PictureGrid: View {
    @ObservedObject var model: AppModel
    @State private var adding = false
    @State private var renaming: Tile?
    @State private var newName = ""
    private var tiles: [Tile] { TileCatalog.builtIns + model.myTiles }
    private let columns = [GridItem(.adaptive(minimum: 76), spacing: 10)]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(TileCatalog.groups, id: \.self) { group in
                let inGroup = tiles.filter { $0.group == group }
                if !inGroup.isEmpty || group == TileCatalog.myGroup {
                    Text(group).font(.subheadline.weight(.semibold)).foregroundStyle(Theme.inkSoft)
                    LazyVGrid(columns: columns, spacing: 10) {
                        ForEach(inGroup) { tile in
                            Button { model.tap(tile) } label: { TileFace(tile: tile, size: 64, showLabel: true) }
                                .buttonStyle(.plain)
                                .accessibilityLabel(tile.label)
                                .contextMenu {
                                    if !tile.builtIn {
                                        Button("Rename", systemImage: "pencil") { newName = tile.label; renaming = tile }
                                        Button("Delete", systemImage: "trash", role: .destructive) { model.deleteTile(tile) }
                                    }
                                }
                        }
                        if group == TileCatalog.myGroup {
                            Button { adding = true } label: {
                                VStack(spacing: 4) {
                                    Image(systemName: "plus").font(.title).frame(width: 64, height: 64)
                                    Text("Add").font(.footnote.weight(.medium))
                                }
                                .foregroundStyle(Theme.sky)
                                .padding(6)
                                .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.sky, style: StrokeStyle(lineWidth: 1.5, dash: [5])))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Add a picture tile")
                        }
                    }
                }
            }
        }
        .sheet(isPresented: $adding) { AddTileView(model: model) }
        .alert("Rename tile", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $newName)
            Button("Save") { if let t = renaming { model.renameTile(t, to: newName) } }
            Button("Cancel", role: .cancel) {}
        }
    }
}

/// One tile: picture with its label underneath.
struct TileFace: View {
    let tile: Tile
    let size: CGFloat
    let showLabel: Bool

    var body: some View {
        VStack(spacing: 4) {
            picture
                .resizable()
                .scaledToFit()
                .frame(width: size, height: size)
                .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
            if showLabel {
                Text(tile.label).font(.footnote.weight(.medium)).foregroundStyle(Theme.ink).lineLimit(1)
            }
        }
        .padding(6)
        .background(Theme.card, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Theme.line))
    }

    private var picture: Image {
        if tile.builtIn { return Image("tile-\(tile.id)") }
        return TileFiles.load(tile.id).map { Image(uiImage: $0) } ?? Image(systemName: "photo")
    }
}
