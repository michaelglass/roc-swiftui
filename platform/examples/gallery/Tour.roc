## The gallery's tests as a person uses it, run at once by `roc test` (main.roc) and by real taps on
## a simulator (ui-tests.roc).
import ui.UiTest

Tour := [].{

	# readme: ui-test
	tests : List(UiTest)
	tests = [
		{
			name: "a glass poured, then cleared",
			steps: [
				OpenTab("Controls"),
				See("0.5 of 2.0 litres"),
				Choose({ of: "size", choice: "Large" }),
				Choose({ of: "drink", choice: "Tea" }),
				See("A glass of Tea"),
				Tap("pour"),
				See("1.0 of 2.0 litres"),
				Tap("clear"),
				Answer("Keep"),
				See("1.0 of 2.0 litres"),
				Tap("clear"),
				Answer("Clear"),
				See("Nothing yet of 2.0 litres"),
			],
		},
		# readme: end
		{
			name: "a sheet, a toggle and a note",
			steps: [
				OpenTab("Controls"),
				Turn({ toggle: "remind", to: Off }),
				Tap("show-sheet"),
				See("A sheet"),
				Tap("done"),
				Miss("A sheet"),
				Type({ into: "note", words: "Hot day" }),
				See("Hot day"),
			],
		},
		{
			name: "a card swiped, and a day opened",
			steps: [
				OpenTab("Log"),
				Miss("Remind me"),
				Swipe({ card: "glass", to: Right }),
				See("0.75 of 2.0 litres"),
				Swipe({ card: "glass", to: Left }),
				See("Nothing yet of 2.0 litres"),
				Tap("day-1796644800"),
				See("1.75 litres"),
			],
		},
	]
}
