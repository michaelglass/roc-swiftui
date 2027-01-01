## Every control and modifier there is Swift for, one at a time: `count` is which. Past the last it says so.
app [card] { pf: platform "../embed/platform.roc", ui: "../../roc/main.roc", view: "../../../view/roc/main.roc" }

import pf.Wish
import ui.ControlWords
import ui.Draw
import view.View
import Every

card : { name : Str, count : U64 } -> View(Wish)
card = |{ name, count }| {
	address = ControlWords.Address.parse("https://example.com/picture.png") ?? crash "an address is none"
	match Every.all(Rename("heard"), address).get(count) {
		Ok({ drawn, .. }) => Draw.vstack({}, [Draw.text(name, {}), drawn])
		Err(_) => Draw.text("The end", {})
	}
}
