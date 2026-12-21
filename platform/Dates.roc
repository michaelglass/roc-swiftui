## Today's date where the person is: the Gregorian year, month and day in the phone's time zone,
## whatever calendar the phone shows. It asks nothing of the person. A date is only true until
## midnight or the next time zone: an app that shows one asks again when it comes back to the
## foreground (`program.foreground`).
import AddressBook

Dates := [].{

	## A real date. Only `Date.of` makes one, so none is Feb 30, or Feb 29 outside a leap year. Its
	## month and day are a birthday's types, so the two compare as they are.
	Date :: { year : U16, month : AddressBook.Month, day : AddressBook.Day }.{
		is_eq : _

		## The date on `day` of `month` in `year`, if there is one.
		of : U16, AddressBook.Month, U8 -> Try(Dates.Date, [Impossible])
		of = |in_year, in_month, on_day|
			match AddressBook.Birthday.of(in_month, on_day, Known(in_year)) {
				Ok(real) => Ok({ year: in_year, month: real.month(), day: real.day() })
				Err(Impossible) => Err(Impossible)
			}

		## The year.
		year : Dates.Date -> U16
		year = |date| date.year

		## The month.
		month : Dates.Date -> AddressBook.Month
		month = |date| date.month

		## The day of the month.
		day : Dates.Date -> AddressBook.Day
		day = |date| date.day
	}

	## A time of day, to the minute. Only `Time.of` makes one, so none is 24:00 or 9:75.
	Time :: { hour : U8, minute : U8 }.{
		is_eq : _

		## The time `minute` minutes past `hour`, on a 24-hour clock, if there is one.
		of : U8, U8 -> Try(Dates.Time, [Impossible])
		of = |at_hour, at_minute| if (at_hour < 24 and at_minute < 60) Ok({ hour: at_hour, minute: at_minute }) else Err(Impossible)

		## The hour, 0 to 23.
		hour : Dates.Time -> U8
		hour = |time| time.hour

		## The minutes past the hour.
		minute : Dates.Time -> U8
		minute = |time| time.minute
	}

	## Today as the host reads it off the phone's clock.
	Parts := { year : I64, month : I64, day : I64 }

	## The date of the host's parts. The phone's own calendar makes only real dates, so parts that
	## are none are the host's mistake, and stop the app.
	date_of : Dates.Parts -> Dates.Date
	date_of = |{ year, month, day }|
		match (year.to_u16_try(), AddressBook.Month.from_i64(month), day.to_u8_try()) {
			(Ok(in_year), Ok(in_month), Ok(on_day)) =>
				match Dates.Date.of(in_year, in_month, on_day) {
					Ok(date) => date
					Err(Impossible) => crash "the host's date does not exist: ${year.to_str()}-${month.to_str()}-${day.to_str()}"
				}
			_ => crash "the host's date does not exist: ${year.to_str()}-${month.to_str()}-${day.to_str()}"
		}
}

expect Dates.Date.of(2028, February, 29).is_ok()
expect Dates.Date.of(2027, February, 29) == Err(Impossible)
expect Dates.Date.of(0, January, 1) == Err(Impossible)
expect Dates.Time.of(23, 59).is_ok()
expect Dates.Time.of(24, 0) == Err(Impossible)
expect Dates.Time.of(9, 60) == Err(Impossible)
