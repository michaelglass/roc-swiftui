// The gallery's slots, which the host half (packages/ui/host) knows by the name `AppSlot`.

// readme: slots
/// Where the gallery's trees are drawn: its one tree at the top, and the footer slot its Words page
/// holds (`Draw.slot("footer")`). This platform draws one tree, so the footer stays empty; a
/// platform that draws more fills each slot `Draw.slot` names.
enum GallerySlot: String, Sendable, TreeSlots {
    /// The slot whose tree is at the top of the view.
    case top
    /// The slot the Words page holds.
    case footer
}

/// The slots the host half draws in: the gallery's.
typealias AppSlot = GallerySlot
// readme: end
