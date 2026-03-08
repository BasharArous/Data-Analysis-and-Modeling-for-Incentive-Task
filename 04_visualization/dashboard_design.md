# Referral-Performance Dashboard

## 1) Dashboard Design Document

If I’m building a referral-performance dashboard for Product and Revenue, I want it to answer four questions in this order:

1. What’s the current health?  
2. What changed recently?  
3. Who is doing well or poorly?  
4. Why might that be happening?  

So I’d structure the page from top to bottom as:

- “headline KPIs,”  
- then “trends,”  
- then “customer comparisons,”  
- then “behavior patterns,”  
- and finally a small “data trust” section so no one misreads a tracking artifact as a business outcome.

### layout

**Top row: KPI tiles**  
- fast health check: sessions, CTR, median time-to-click, invalid event rate

**Row 2: Daily trend lines**  
- volume + CTR over time

**Row 3: Customer performance leaderboard**  
- CTR and volume together

**Row 4: Timing patterns heatmap**  
- day-of-week × hour-of-day CTR

**Row 5: Funnel view + data quality monitor**  
- page load → click, plus invalid event types trend

The key is to keep it “decision-first.” The dashboard shouldn’t just show charts; it should make it obvious where to look and what to do next.

---

## 2) Visualizations (4–6), each with rationale + expected insights

### Visualization 1: Referral Campaign Snapshot (Selected Period)

**Chart type:** KPI tiles  

**It shows:**  
- Total sessions  
- sessions with page load  
- sessions with recommend click  
- session CTR  
- median time-to-click  
- invalid event rows  

**Business value:**  
This is the fastest way to understand “are referral campaigns healthy right now?” without digging. Also, because EMPTY_VALUE exists in the data, I want an explicit “data trust” metric visible up front so no one celebrates or panics over noisy instrumentation.

**Insights I’d expect to highlight:**  
- CTR direction  
- whether time-to-click is fast or sluggish  
- whether invalid events are significant enough to bias interpretation  

---

### Visualization 2: Daily Sessions and CTR Trend

**Chart type:** line chart (two lines) or line + bars  

**It shows:**  
- Sessions with page load  
- sessions with click  
- session CTR by day  

**Business value:**  
This is where “something changed” shows up. Product sees timing of UX changes, Revenue sees campaign spikes, and both see whether changes improved efficiency or just increased volume.

**Insights I’d look for:**  
- days where volume jumps but CTR drops (traffic quality issue)  
- or CTR rises with stable volume (product/messaging improvements)  

---

### Visualization 3: Customer Performance Leaderboard (CTR vs Volume)

**Chart type:** bar chart + table, or scatter plot (CTR on Y, sessions on X)  

**It shows:**  
- 30-day CTR per customer, alongside session volume  

**Business value:**  
Revenue teams need a “who do we prioritize?” view. High volume + low CTR is usually the best opportunity for impact; high CTR + high volume is where best practices come from.

**Insights I’d expect:**  
- a short list of “stars”  
- a short list of “needs attention”  
- a quick sense of whether performance is driven by a few big customers or spread evenly  

---

### Visualization 4: CTR Heatmap by Day-of-Week and Hour

**Chart type:** heatmap  

**It shows:**  
- CTR (clicks ÷ page loads) for each hour/day-of-week cell  

**Business value:**  
When it comes to improving engagement without changing the product, timing is one of the cheapest levers. This view tells Product when users are most receptive and tells Revenue when campaigns should ideally drive traffic. It also flags suspicious “odd-hour” clustering that can indicate automation or tracking artifacts.

**Insights I’d expect:**  
- clear high-performing windows (where prompts and campaigns are most effective)  
- low-performing windows to deprioritize  

---

### Visualization 5: Funnel Summary (Session-based) + FAQ Context

**Chart type:** funnel chart (or stacked bar)  

**It shows:**  
- sessions with page load → sessions with click  
- plus sessions with FAQ click as context  

**Business value:**  
This is the simplest “story” chart for stakeholders: how many sessions enter the experience and how many take the key next step. FAQ clicks give a hint about uncertainty; high FAQ usage with low CTR often points to unclear messaging or a confusing referral page.

**Insights I’d expect:**  
- drop-off magnitude  
- customers with friction signals  
- where to focus UX experiments  

---

### Visualization 6: Tracking Health — Invalid Event Types Over Time

**Chart type:** line chart + small table  

**It shows:**  
- invalid event rate by day  
- breakdown of invalid event types  

**Business value:**  
Because EMPTY_VALUE is present in the raw data, this is the “are we measuring correctly?” guardrail. If this spikes, it can explain KPI volatility without blaming product or campaigns.

**Insights I’d expect:**  
- whether invalid events are stable or trending up  
- confirmation that the dominant invalid category is the “Unknown” bucket derived from EMPTY_VALUE  



