## A second record the host holds boxed, nested in a namespace: its box is a Swift type of its
## own, `Kept.Tally`, which no wrapper taking `Held`'s box accepts (glue/typed/run.sh's doors).
Kept := [].{
	Tally := { count : U64 }
}
