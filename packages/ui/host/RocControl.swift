import SwiftUI

/// A SwiftUI control with a Swift file of its own (packages/ui/controls), compiled only into an app whose Roc
/// names its tag (scripts/controls.sh): its looks and values, parsed once from its element.
protocol RocControl: Equatable, Sendable {
    /// Its element's name in Roc's view, `roc-swiftui-control(slider)`: scripts/controls.sh looks for it.
    static var tag: String { get }

    /// Its parse; a fatal error for anything `Controls.roc` does not send.
    init(reading read: inout Attributes)

    associatedtype Shown: View

    /// SwiftUI's view of it, holding `children`; `send` takes a change to its route.
    @MainActor func shown(_ children: RocChildren, send: @escaping @MainActor (Route, String) -> Void) -> Shown
}

/// What a control holds, drawn in order.
struct RocChildren: View {
    let children: [RocChild]
    let event: @MainActor (Route, [UInt8]) -> Void

    var body: some View {
        ForEach(children) { child in RocElementView(child: child, event: event) }
    }
}

/// Any control, compared by what it is and what it holds.
struct AnyRocControl: Equatable, Sendable {
    let control: any RocControl

    static func == (a: AnyRocControl, b: AnyRocControl) -> Bool { a.control.same(as: b.control) }
}

extension RocControl {
    fileprivate func same(as other: any RocControl) -> Bool { (other as? Self) == self }

    /// Its view, whatever its type.
    @MainActor
    func any(_ children: RocChildren, send: @escaping @MainActor (Route, String) -> Void) -> AnyView {
        AnyView(shown(children, send: send))
    }
}

extension Attributes {
    /// The attribute `name`: a finite number, as Roc writes an `F64`.
    mutating func double(_ name: String) -> Double {
        let value = string(name)
        guard let number = Double(value), number.isFinite else { wrong(name, value) }
        return number
    }

    /// The attribute `name` as `read` reads it, or `nil` when the app leaves it to SwiftUI.
    mutating func option<Value>(_ name: String, _ read: (inout Attributes) -> Value) -> Value? {
        has(name) ? read(&self) : nil
    }

    /// The attribute `name`: `true` or `false`.
    mutating func flag(_ name: String) -> Bool { (word(name) as RocFlag) == .on }

    /// The attribute `name`: an address the app wrote, which must be one.
    mutating func address(_ name: String) -> URL {
        let value = string(name)
        guard let address = URL(string: value) else { wrong(name, value) }
        return address
    }

    /// The attribute `name`: two finite numbers, the first not above the second.
    mutating func range(_ name: String) -> ClosedRange<Double> {
        let value = string(name)
        let ends = value.split(separator: " ").compactMap { Double($0) }
        guard ends.count == 2, ends.allSatisfy(\.isFinite), ends[0] <= ends[1] else { wrong(name, value) }
        return ends[0]...ends[1]
    }
}
