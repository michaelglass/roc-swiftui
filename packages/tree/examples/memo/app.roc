## The memo example of `packages/tree`: a screen showing the sum of its numbers, made again only
## when the numbers move.
app [sum, view] { pf: platform "./platform.roc", tree: "../../roc/main.roc" }

import pf.Screen
import tree.Memo

# readme: sum
## The sum of the screen's numbers: declared once, beside the view, as a top-level value.
sum : Memo(Screen.Model, List(U64), U64)
sum = Memo.of(|model| model.numbers, |numbers| List.sum(numbers))

# readme: end

## The screen, drawn with the sum the memo handed it.
view : Screen.Model, U64 -> Str
view = |model, total| "${model.label}: ${total.to_str()}"
