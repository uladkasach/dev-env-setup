# F40 — a `week` snapshot's month is 31 days

## .the fork
S20 keeps the newest of each week for one month. a lifecycle rule counts whole days, so "a month" needs a number: 28, 30, or 31.

## .taken
31. a `week` snapshot then never leaves before a calendar month has passed, whatever month it falls in. the extra days cost cents.

## .rework
clean: one constant (`GROVE_BACKUP_CLASS_WINDOW_DAYS[week]`) and one infra rule value.

## .confidence
80%. the wisher may mean 28 (four weeks) or 30.

## .where
blueprint `GROVE_BACKUP_CLASS_WINDOW_DAYS`; the infra dispatch's values.

## .verdict
settled (S23): 31 days.
