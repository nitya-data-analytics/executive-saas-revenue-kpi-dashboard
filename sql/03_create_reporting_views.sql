-- Project: Executive SaaS & Revenue KPI Dashboard
-- File: sql/03_create_reporting_views.sql
-- Purpose: Curated views consumed directly by Power BI and Tableau.
--          All aggregation lives here so every dashboard reports consistent numbers.

USE saas_revenue_dw;

-- ---------------------------------------------------------------------------
-- 1. Monthly MRR movement: the core revenue view.
--    starting_mrr is the closing MRR of the prior month, reconstructed from
--    the movement columns so NRR can be computed without a self-join on facts.
-- ---------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_mrr_monthly;

CREATE VIEW vw_mrr_monthly AS
SELECT
    d.date_key,
    d.year_month,
    d.full_date                                  AS month_start,
    d.year,
    d.quarter,
    ROUND(SUM(f.new_mrr), 2)                     AS new_mrr,
    ROUND(SUM(f.expansion_mrr), 2)               AS expansion_mrr,
    ROUND(SUM(f.contraction_mrr), 2)             AS contraction_mrr,
    ROUND(SUM(f.churn_mrr), 2)                   AS churned_mrr,
    ROUND(SUM(f.new_mrr + f.expansion_mrr - f.contraction_mrr - f.churn_mrr), 2)
                                                 AS net_new_mrr,
    ROUND(SUM(f.mrr_balance), 2)                 AS ending_mrr,
    ROUND(SUM(f.mrr_balance)
          - SUM(f.new_mrr + f.expansion_mrr - f.contraction_mrr - f.churn_mrr), 2)
                                                 AS starting_mrr,
    COUNT(DISTINCT CASE WHEN f.is_active = 1 THEN f.customer_key END)
                                                 AS active_customers,
    COUNT(DISTINCT CASE WHEN f.churn_mrr > 0 THEN f.customer_key END)
                                                 AS churned_customers
FROM fact_mrr_movements f
JOIN dim_date d ON d.date_key = f.date_key
GROUP BY d.date_key, d.year_month, d.full_date, d.year, d.quarter;

-- ---------------------------------------------------------------------------
-- 2. Net revenue retention by month.
--    NRR = (starting MRR + expansion - contraction - churn) / starting MRR
--    A value above 100% means the existing base grew without new logos.
-- ---------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_retention_monthly;

CREATE VIEW vw_retention_monthly AS
SELECT
    date_key,
    year_month,
    month_start,
    starting_mrr,
    expansion_mrr,
    contraction_mrr,
    churned_mrr,
    CASE WHEN starting_mrr > 0 THEN
        ROUND(100 * (starting_mrr + expansion_mrr - contraction_mrr - churned_mrr)
              / starting_mrr, 2)
    END AS nrr_pct,
    CASE WHEN starting_mrr > 0 THEN
        ROUND(100 * (starting_mrr - contraction_mrr - churned_mrr) / starting_mrr, 2)
    END AS grr_pct
FROM vw_mrr_monthly;

-- ---------------------------------------------------------------------------
-- 3. Customer-month detail for drill-through pages.
-- ---------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_customer_monthly;

CREATE VIEW vw_customer_monthly AS
SELECT
    d.year_month,
    d.month_start,
    c.customer_id,
    c.customer_name,
    c.segment,
    c.industry,
    r.region,
    r.sales_team,
    ch.channel,
    ch.channel_type,
    p.plan_name,
    p.plan_tier,
    p.billing_frequency,
    f.new_mrr,
    f.expansion_mrr,
    f.contraction_mrr,
    f.churn_mrr,
    f.mrr_balance,
    f.is_active
FROM fact_mrr_movements f
JOIN dim_date d     ON d.date_key     = f.date_key
JOIN dim_customer c ON c.customer_key = f.customer_key
JOIN dim_region r   ON r.region_key   = f.region_key
JOIN dim_channel ch ON ch.channel_key = f.channel_key
JOIN dim_plan p     ON p.plan_key     = f.plan_key;

-- ---------------------------------------------------------------------------
-- 4. Segment performance for the drill-through targets.
-- ---------------------------------------------------------------------------
DROP VIEW IF EXISTS vw_mrr_by_segment;

CREATE VIEW vw_mrr_by_segment AS
SELECT
    d.year_month,
    d.month_start,
    r.region,
    p.plan_tier,
    ch.channel,
    COUNT(DISTINCT f.customer_key)               AS customers,
    ROUND(SUM(f.mrr_balance), 2)                 AS mrr,
    ROUND(SUM(f.new_mrr), 2)                     AS new_mrr,
    ROUND(SUM(f.expansion_mrr), 2)               AS expansion_mrr,
    ROUND(SUM(f.contraction_mrr), 2)             AS contraction_mrr,
    ROUND(SUM(f.churn_mrr), 2)                   AS churned_mrr,
    ROUND(SUM(f.new_mrr + f.expansion_mrr - f.contraction_mrr - f.churn_mrr), 2)
                                                 AS net_new_mrr
FROM fact_mrr_movements f
JOIN dim_date d     ON d.date_key     = f.date_key
JOIN dim_region r   ON r.region_key   = f.region_key
JOIN dim_channel ch ON ch.channel_key = f.channel_key
JOIN dim_plan p     ON p.plan_key     = f.plan_key
GROUP BY d.year_month, d.month_start, r.region, p.plan_tier, ch.channel;

-- Validation queries used when building the dashboard.
SELECT * FROM vw_mrr_monthly ORDER BY year_month;
SELECT * FROM vw_retention_monthly ORDER BY year_month;
