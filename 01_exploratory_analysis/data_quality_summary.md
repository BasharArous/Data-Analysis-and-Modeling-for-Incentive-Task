# Notes on parsing and SQL semantics

I am listing below the approach I followed for part 1 of the assignment: 

##  Data Summary

Some statistics about the dataset:

- 120,104 total rows
- spanning the period from 2021-12-31 to 2022-01-09
- with 100,000 distinct event_ids
- 8 customers
- and 99 users

The fact that distinct_event_id_event_type_pairs = 120,104 implies every row is already unique at the (event_id, event_type) grain in the raw table, which matches what we’d want if each record represents one specific event instance.

### Completeness and basic validity checks
The missing value checks resulted (0 missing values across all fields), and the timestamp anomaly checks also look clean (no null timestamps, no future timestamps, no “very old” timestamps). IP and email “basic pattern” checks also came back with 0 missing and 0 invalid patterns, which suggests the raw payload is consistently populated.


The unexpected event type EMPTY_VALUE, appears 9,993 times (and it’s the only value outside the allowlist).

The distribution of other event types:

- ReferralPageLoad (90,007)
- ReferralRecommendClick (10,092)
- FaqClick (10,012)
- EMPTY_VALUE (9,993)


### Consistency checks
- The duplicate checks returned no duplicate groups neither by (event_id, event_type) nor exact-row duplicates
- The cross-field anomaly check returned no cases where the same event_id mapped to multiple customers, users, emails or IPs

So the only main observation in this part is the EMPTY_VALUE, while the rest of the data is consistent with the expected event description.
