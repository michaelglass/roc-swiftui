## Generates packages/ui's SwiftUI vocabulary from SwiftUI's symbol graph (the list of names
## SwiftUI publishes), as a glue spec: `roc glue` runs it against anchor.roc, which it ignores,
## and writes the files it returns. It reads the committed, trimmed snapshot of the graph in
## graph/ (refreshed on purpose, by `mise run ui-gen-refresh`), so a new Xcode never changes
## the files.
##
## Part of the generator of packages/ui's vocabulary, which is cut down from Luke Boswell's
## roc-native-macos, platform/Ui.roc at 1b4142f
## (https://github.com/lukewilliamboswell/roc-native-macos; Copyright © 2026 Luke Boswell;
## Universal Permissive License v1.0, UPL-1.0, LICENSES/UPL-1.0.txt).
app [make_glue] { pf: platform glue }

import pf.Types
import pf.File
import Gen
import Spec
import "graph/SwiftUICore.symbols.json" as core : Str
import "graph/SwiftUI.symbols.json" as ui : Str
import "graph/SwiftUI@SwiftUICore.symbols.json" as ui_on_core : Str

make_glue : List(Types) -> Try(List(File), Str)
make_glue = |_types|
	Gen.files([core, ui, ui_on_core], Spec.spec)
		.map_ok(|files| files.map(|f| { name: f.name, content: f.content }))
		.map_err(|Refused(why)| "ui-gen: ${why}")
