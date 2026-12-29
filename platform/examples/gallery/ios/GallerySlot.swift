// The gallery's slots, which the host half (packages/ui/host) knows by the name `AppSlot`.

// readme: slots
/// Where the gallery's views are drawn: its one view at the top, and the footer slot its Words page
/// holds (`Draw.slot("footer")`). This platform draws one view, so the footer stays empty; a
/// platform that draws more fills each slot `Draw.slot` names.
enum GallerySlot: String, Sendable, ViewSlots {
    /// The slot whose view is at the top.
    case top
    /// The slot the Words page holds.
    case footer
}

/// The slots the host half draws in: the gallery's.
typealias AppSlot = GallerySlot
// readme: end
