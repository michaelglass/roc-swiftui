## A union of one tag whose payload is a list of a named record (roc-lang/roc#13569: Roc's
## Rust glue names the element, `Frame`, as the union's type). Here it is an enum whose
## case holds `[Frame]`.
import Frame

Answer := [Frames(List(Frame))]
