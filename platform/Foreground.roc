## What the app does when the person comes back to it, having left it for the Home Screen, another
## app or a locked phone: nothing (`Ignored`), or hears a message, as an app that shows today's
## date does to ask for it again. A launch is no return: `init` is what hears that.
Foreground(msg) := [Ignored, Heard(msg)]
