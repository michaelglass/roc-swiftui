## Gives the platform's `Memo.of` an effectful function where it takes a pure one: `roc check`
## must refuse it.
app [chart] { pf: platform "./platform.roc", tree: "../../../../roc/main.roc" }

import pf.Host
import tree.Memo

made! : Str => U64
made! = |text| Host.count!(text)

chart : Memo(Str, Str, U64)
chart = Memo.of(|source| source, made!)
