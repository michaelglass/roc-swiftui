## Writes the gallery's UI tests for its UI test target to read:
##   scripts/roc.sh glue platform/examples/gallery/ui-tests.roc <directory> platform/main.roc
## `roc glue` runs it and writes the file it returns; it ignores the platform it is given.
app [make_glue] { pf: platform glue, ui: "../../../packages/ui/roc/main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Types
import pf.File
import ui.UiTest
import Tour

make_glue : List(Types) -> Try(List(File), Str)
make_glue = |_types| Ok([{ name: "ui-tests.txt", content: UiTest.sent(Tour.tests) }])
