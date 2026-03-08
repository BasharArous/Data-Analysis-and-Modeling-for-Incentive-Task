# Data Model discussion

Because the raw dataset is already consistent at the (event_id, event_type) level and has complete fields, the model can stay simple and analytics-friendly with:

 - An atomic events fact that keeps everything at the lowest useful level, one row per (event_id, event_type).
 
 - A session rollup fact at one row per event_id because it makes business questions (CTR, conversion, time-to-click) far easier for non-technical consumers to query without rebuilding funnel logic in every dashboard.

Dimensions that could naturally be derived from the given data would be: 

- dim_user: to isolate and group user related data (email, ip) with potential derived fields like email_domain, or geographic ip lookup to map ip to geographical area. Note: Since this dimension contains sensitive data that is classified as PII under GDPR, I created at with a suffix _pii to mark that such table should be have a restricted access.

- dim_date: to pre-calculate different date granularities for ease of use.

- dim_hour: to support hourly analysis and peak-hour flagging.

In a production scenario, I can envision other dimensions for **customer** and possibly **event_detail**, but since in the provided data there is only customer_id and event_type I made the design decision to keep them in the fact.

The above mentioned set of facts and dimensions should be enough to cover the analysis requirements (customer performance, user patterns, time-of-day/day-of-week). 

For the known issue of EMPTY_VALUE in event_type column, my approach is to standardize it to “Unknown” and flag it as invalid, so analytics can exclude it cleanly while still keeping it visible for monitoring.