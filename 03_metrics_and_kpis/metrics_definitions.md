# KPI Definitions

## 1) KPI 1 — Referral Session CTR (Customer + Day)

I think the cleanest way to judge whether referral campaigns are actually driving engagement is to look at what share of referral “sessions” (where a session is everything tied together by the same event_id) progress from a ReferralPageLoad to a ReferralRecommendClick. When it comes to comparing customers fairly, using a session-level CTR keeps us from over-counting noisy repeats and gives us a simple “did the referral experience work?” signal each day. This KPI helps us quickly spot which customers are improving or degrading over time, and it also gives us a baseline we can pair with volume so we don’t overreact to tiny sample sizes.


---

## 2) KPI 2 — Unique User Click Rate (Customer + Week)

When it comes to engagement quality, I’m usually less interested in “how many clicks happened” and more interested in “how many different people clicked.” This KPI looks at users who had a referral page load and asks: what percentage of those unique users clicked within the same week for a given customer? It’s valuable because it separates broad reach and genuine interest from situations where a small number of users are clicking repeatedly. It also helps us understand whether a program is expanding adoption (more distinct users taking action) versus just intensifying activity among a small core.

---

## 3) KPI 3 — CTR by Day-of-Week + Hour

I think one of the fastest wins in referral performance is simply timing—people behave differently depending on the hour and the day. This KPI breaks CTR down by day-of-week and hour-of-day, so we can see patterns like “click intent peaks mid-week afternoons” or “weekends are all page loads with low follow-through.” It’s valuable because it directly informs campaign scheduling, staffing expectations, and even product decisions like when to surface referral prompts. It also helps us detect weird patterns that might indicate tracking issues (e.g., clicks clustering at odd hours).

---

## 4) KPI 4 — Median Time-to-Click (Customer + Week)

Even if CTR looks healthy, I still want to know how much friction users are experiencing—because slow engagement often signals confusion, weak messaging, or a poor landing experience. This KPI measures the median time between the first page load and the first recommend click within the same event_id session (only when the click happens after the load). It’s valuable because the median is robust to outliers, and it gives us an intuitive “how quickly do users decide?” measure. If one customer has a decent CTR but a long median time-to-click, that often suggests we can improve the experience without changing the traffic source.

---

## 5) KPI 5 — Repeat Engagement Rate (Customer + Week)

When it comes to durable program value, I’m often interested in whether users come back—not just whether they click once. This KPI asks: among users active in referral sessions for a customer in a given week, what share had two or more distinct sessions (event_ids)? It’s valuable because it signals whether the referral experience is sticky and habit-forming versus a one-off curiosity. It also helps identify customers whose referral programs are building sustained engagement, which usually correlates with better downstream outcomes.

---

## 6) KPI 6 — High vs Low Performing Customers (30-day CTR Tiering)

I think it’s useful to turn a long list of customer metrics into an actionable shortlist, and percentile tiering is a simple way to do that. This KPI calculates each customer’s 30-day session CTR and then classifies customers as HIGH, MID, or LOW performers based on the distribution (top and bottom quartiles). It’s valuable because it gives teams a clear prioritization framework: we can investigate what top performers are doing right, and we can target low performers for enablement, troubleshooting, or experiments. It also avoids arbitrary thresholds by anchoring “good” and “bad” to actual observed performance.

---

## 7) KPI 7 — Anomalous Session Rate (Customer + Day)

Before trusting any performance metric, I want a quick read on whether the underlying tracking is behaving. This KPI measures the share of activity flagged as anomalous—specifically, cases where the same event_id appears to map to multiple customers or users, which shouldn’t happen if event_id truly represents a coherent related-event chain. It’s valuable because it tells us when CTR or conversion patterns might be distorted by instrumentation or ingestion problems, and it helps us decide whether we should treat a customer’s results as reliable or investigate data integrity first.

---

## Notes on correctness and edge cases

- **Zero denominators**: All rates use `NULLIF(denominator, 0)` to avoid divide-by-zero and return `NULL` when the metric is undefined.
- **CTR definition**: Session CTR uses `event_id` linkage (session rollup). The hour/day CTR uses event counts (`ReferralRecommendClick` ÷ `ReferralPageLoad`) as a practical exposure-to-action ratio. CTR generally means “clicks ÷ impressions/exposures.”
- **Time-to-click**: Negative durations (click earlier than load) are excluded as anomalies. Median time-to-click uses `percentile_cont(0.5)` as a PostgreSQL ordered-set aggregate.
- **Conversion framing**: The page load → click path is treated as a simple conversion funnel, which is a standard marketing/product analytics construct (defined target action following an exposure).

