## What the app asks of the screen itself, beside what is drawn: the parts are the ones the view
## names (`Draw.named`). One that is not on the screen, nor within a second, is let be.
ScreenMove := [Focus(Str), ScrollTo(Str), HideKeyboard].{
	is_eq : _
}
