# AI Prompts Used

## Part 1 — Exploratory Analysis
**Prompt:**
Create a SQL queries that assess data quality:
- timestamp issues and parsing requirements
- anomalies (same event_id with different customer_id/user_id)

**Used partially for:** `01_exploratory_analysis/data_quality_queries.sql`

---

## Part 2 — Data Modeling 
**Prompt:**
Provided with the following DDL that represent a star schema of referral data model, add logic to:
- standardize event_type and handle EMPTY_VALUE
- populate dimension tables
- populate fact_events and a session rollup fact table
**DDL can be found in:** `02_data_modeling/ddl_statements.sql`
**Used partially for:** `transformation_queries.sql`

---

## Part 3 — Metrics & KPIs
**Prompt:**
Define several KPIs that answer:
1) referral effectiveness
2) best-performing customers
3) time-of-day/day-of-week patterns
4) high vs low performing campaigns
Provide PostgreSQL SQL queries using the modeled tables.

**Used partially for:** `03_metrics_and_kpis/metrics_definitions.md`, `metric_queries.sql`

---

## Part 4 — Dashboard Design
**Prompt:**
Propose a dashboard layout with 8 visualizations for Product and Revenue.
For each, provide chart type, description, metrics/dimensions, rationale, expected insights, and SQL.

**Used partially for:** `04_visualization/dashboard_design.md`, `visualization_queries.sql`

---

## Writing / Formatting Support


**Prompt:**
Convert the first 10 rows of query output into a Markdown table.

**Used for:** Markdown tables embedded in `metrics_queries.md` 

Generate the README file.

**Used for:** Generating the README.md file