## Analytics readiness and data considerations

The provided data is in a good shape for analytics: it’s complete, timestamped cleanly, and behaves consistently at the event grain, which makes trend and funnel analysis reliable. 

One apparent thing is the data is that event mix is heavily weighted toward ReferralPageLoad, with meaningful volumes of ReferralRecommendClick and FaqClick, so there’s enough signal to analyze both engagement and friction patterns across customers and time. The one thing that stands out is the presence of EMPTY_VALUE as an unexpected event type at a non-trivial volume, which is why the dashboard includes a tracking-health monitor and treats those events as invalid for KPI computation.

---

## Business impact and how the dashboard drives action

- From a business impact perspective, the dashboard is meant to drive action in three ways:

  1. **Prioritization via customer leaderboard**  
     First, the customer leaderboard makes it easy to prioritize: focus on customers that have high session volume but low CTR because improving them yields the biggest lift.

  2. **Intervention timing via heatmap and trends**  
     Second, the timing heatmap and daily trend charts help teams decide when and where to intervene—if CTR is consistently higher during certain hours or days, campaigns and in-product referral prompts should be biased toward those windows.

  3. **Product opportunities via funnel and time-to-click**  
     Third, the funnel and time-to-click metrics point to product opportunities: if users load the page but hesitate, or frequently open the FAQ, the referral landing experience likely needs clearer messaging, stronger incentives, or simpler next steps.
