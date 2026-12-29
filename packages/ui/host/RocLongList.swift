import SwiftUI

/// A scroll of `count` rows of one height, of which Roc has built `children`, the first of them row
/// `from`. The rest are empty room of the height the first built row has. When the scroll nears
/// rows not built, Roc is asked for them (`rows`, as `from,to`), once for each range.
struct RocLongList<Row: View>: View {
    /// How many rows the list has.
    let count: Int
    /// The first row built.
    let from: Int
    /// The rows built.
    let children: [RocChild]
    /// Asks Roc for rows.
    let rows: @MainActor (Range<Int>) -> Void
    /// Draws a row.
    @ViewBuilder let row: (RocChild) -> Row
    /// A row's height: 44 until one is measured.
    @State private var height: CGFloat = 44
    @State private var showing: Range<Int> = 0..<0

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView {
                VStack(spacing: 0) {
                    Color.clear.frame(height: height * CGFloat(from))
                    ForEach(children) { child in
                        row(child)
                            .fixedSize(horizontal: false, vertical: true)
                            .onGeometryChange(for: CGFloat.self, of: { $0.size.height }) { measured in
                                if child.id == children.first?.id, measured > 0 { height = measured }
                            }
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .frame(height: height)
                    }
                    Color.clear.frame(height: height * CGFloat(max(count - from - children.count, 0)))
                }
            }
            .scrolledByName(proxy)
        }
        .onScrollGeometryChange(for: Range<Int>.self) { [height, count] shown in
            LongListRows.showing(
                offset: shown.visibleRect.minY, room: shown.visibleRect.height, height: height, count: count)
        } action: { _, now in
            showing = now
        }
        // Asked again whenever what shows, what is built or the count changes, and not otherwise.
        .onChange(of: Need(showing: showing, built: from..<(from + children.count), count: count)) { _, need in
            if need.showing.isEmpty { return }
            if let wanted = LongListRows.wanted(showing: need.showing, built: need.built, count: need.count) {
                rows(wanted)
            }
        }
    }

    /// What decides whether rows are asked for.
    private struct Need: Equatable {
        let showing: Range<Int>
        let built: Range<Int>
        let count: Int
    }
}
