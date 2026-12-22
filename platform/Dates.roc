## Today's date where the person is: the Gregorian year, month and day in the phone's time zone,
## whatever calendar the phone shows. It asks nothing of the person. A date is only true until
## midnight or the next time zone: an app that shows one asks again when it comes back to the
## foreground (`program.foreground`).
Dates := [].{

	## A month of the year.
	Month := [January, February, March, April, May, June, July, August, September, October, November, December].{
		is_eq : _

		## The month's number, January 1 to December 12.
		to_u8 : Dates.Month -> U8
		to_u8 = |month|
			match month {
				January => 1
				February => 2
				March => 3
				April => 4
				May => 5
				June => 6
				July => 7
				August => 8
				September => 9
				October => 10
				November => 11
				December => 12
			}

		## The month numbered `number` (1 to 12), if there is one.
		from_i64 : I64 -> Try(Dates.Month, [NoSuchMonth])
		from_i64 = |number|
			match number {
				1 => Ok(January)
				2 => Ok(February)
				3 => Ok(March)
				4 => Ok(April)
				5 => Ok(May)
				6 => Ok(June)
				7 => Ok(July)
				8 => Ok(August)
				9 => Ok(September)
				10 => Ok(October)
				11 => Ok(November)
				12 => Ok(December)
				_ => Err(NoSuchMonth)
			}

		## How many days the month has in `year`: February has 29 in a leap year.
		days : Dates.Month, U16 -> U8
		days = |month, year|
			match month {
				February => if (year % 4 == 0 and year % 100 != 0) or year % 400 == 0 {
					29
				} else {
					28
				}
				April | June | September | November => 30
				January | March | May | July | August | October | December => 31
			}
	}

	## A day of a month, 1 to 31. Only `Date.of` makes one, with its month.
	Day :: { day : U8 }.{
		is_eq : _

		## The day's number.
		to_u8 : Dates.Day -> U8
		to_u8 = |day| day.day
	}

	## A real date. Only `Date.of` makes one, so none is Feb 30, or Feb 29 outside a leap year, or
	## in a year 0. A birthday's month and day (`AddressBook.Birthday`) are these, so the two compare.
	Date :: { year : U16, month : Dates.Month, day : Dates.Day }.{
		is_eq : _

		## The date on `day` of `month` in `year`, if there is one.
		of : U16, Dates.Month, U8 -> Try(Dates.Date, [Impossible])
		of = |in_year, in_month, on_day|
			if in_year >= 1 and on_day >= 1 and on_day <= in_month.days(in_year) {
				Ok({ year: in_year, month: in_month, day: { day: on_day } })
			} else {
				Err(Impossible)
			}

		## The year.
		year : Dates.Date -> U16
		year = |date| date.year

		## The month.
		month : Dates.Date -> Dates.Month
		month = |date| date.month

		## The day of the month.
		day : Dates.Date -> Dates.Day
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
		match (year.to_u16_try(), Dates.Month.from_i64(month), day.to_u8_try()) {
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
