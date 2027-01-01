# Changelog

## Unreleased

- feat!: a part of a view drawn again only once the data it is drawn from has moved in memory
  (`View.lazy`). `View` has one more variant for it, so read a node with `View.look`, which gives an element or a
  text, not with a `match` on the `View` itself. A platform keeps the view on the screen as a `View.Drawn`
  and takes turns with its `turn!`; one that hands its views to the C diff gives it `View.whole(view)`.
- fix: rows that change order are moved, not rebuilt, so each keeps its focus and its scroll place. A host that
  reads patches itself has one more to apply: `ViewPatch.order`.
- feat!: `RocThread.stackProbe` and `deepest`, and `view_stack_paint` and `view_stack_painted`, are gone:
  `view_stack_used`, called on a thread, says the most of its stack it has used, with nothing set up first.
- feat: `View.Drawn.turn` compares two turns for a host that does not compare memory: every lazy part is drawn.
- perf: comparing two long lists takes work in step with their length, not with its square.

## 0.1.0

- feat!: `Tree` is `View`: `Tree.Node(msg)` is `View(msg)`, `Tree.keyed` is `View.keyed`, and so on;
  the package is `packages/view`, imported as `view.View`. On the host, `TreePatch` is `ViewPatch`,
  `TreeSubtree` is `ViewNode`, and `TreeDiff` is `ViewDiff`.
- feat: build a screen as plain data with `Tree`: elements with attributes, texts, events heard
  by tap (`tap`), by typing (`typed`) or not at all (`inert`), and lists keyed whole (`keyed`,
  `keyed_one`).
- feat: send the host only the changes between two screens: `Tree.mount` and `Tree.diff` in Roc,
  and the same bytes from the C diff (`tree_diff` in `host/TreeDiff.h`) for a host that diffs.
- feat: hand a tap or keystroke back to Roc by the node's path (`Tree.dispatch`); a path that no
  longer hears the event is ignored.
- feat: read patches on the host with `TreePatch.parse`.
- feat: compare two trees in tests without their messages (`Tree.unheard`).
- feat: declare costly data a screen is drawn with as a memo (`Memo.of`), made again only when
  its input's memory moved (`Memo.input`, `Memo.now`, `MemoSlot` on the host), with debug checks
  that stop on a selector that builds a new value or a memo that changed without moving
  (`Memo.Checking`, `MemoChecks`).
- feat: call Roc on a thread with the stack the app needs (`RocThread`), and measure it
  (`RocThread.stackProbe`).
- feat: make a Roc archive built for macOS linkable for iOS (`scripts/ios-archive.sh`).
- feat: define Roc's runtime symbols with `runtime/Runtime.c`: the system allocator, `dbg` and a
  failed `expect` reported and the app going on, a `crash` stopping it.
