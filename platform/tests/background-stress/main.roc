## Background work that shares the model's words with turns that change them: each `Go` asks for a
## few jobs over the whole list, and changes the list at once. Its harness runs many, on several threads.
app [program] { pf: platform "../../main.roc", view: "../../../packages/view/roc/main.roc" }

import pf.Effect
import pf.FileImport
import pf.Foreground
import pf.Job
import pf.Service
import view.View

Model : { words : List(Str), asked : U64, right : U64, wrong : U64, last : List(Str) }

Msg : [Go, Joined({ words : List(Str), want : U64, joined : Str })]

program = { init, update, view, services, opening, foreground }

services : List(Service)
services = []

opening : FileImport.Opening(Msg)
opening = Closed

foreground : Foreground(Msg)
foreground = Ignored

init : () -> (Model, List(Effect(Msg)))
init = || ({ words: List.repeat("a word too long to be kept inside the string itself", 200), asked: 0, right: 0, wrong: 0, last: [] }, [])

update : Model, Msg -> (Model, List(Effect(Msg)))
update = |model, msg|
	match msg {
		Go => {
			words = model.words
			want = letters(words)
			job = Effect.start(Job.in_background(|| { words: words.append("${want.to_str()} letters, said on a worker's own thread"), want, joined: Str.join_with(words, "") }, |done| Joined(done)))
			# Changed while the jobs read it: they keep the words as they were.
			({ ..model, words: words.drop_first(1).append("changed on turn number ${model.asked.to_str()}, not on a worker"), asked: model.asked + 1 }, [job, job, job])
		}
		Joined({ words, want, joined }) =>
			if joined.count_utf8_bytes() == want {
				({ ..model, right: model.right + 1, last: words }, [])
			} else {
				({ ..model, wrong: model.wrong + 1, last: words }, [])
			}
	}

letters : List(Str) -> U64
letters = |words| words.fold(0, |sum, word| sum + word.count_utf8_bytes())

view : Model -> View(Msg)
view = |model|
	View.element(
		"ui-vstack",
		[],
		[
			View.hearing("ui-button", [], [View.tap("action", Go)], [Text("Go")]),
			line("${model.right.to_str()} right, ${model.wrong.to_str()} wrong"),
			line("${model.last.len().to_str()} words"),
		],
	)

line : Str -> View(Msg)
line = |words| View.element("ui-text", [], [Text(words)])
