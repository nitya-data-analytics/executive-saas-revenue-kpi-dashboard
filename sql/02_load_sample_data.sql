-- Project: Executive SaaS & Revenue KPI Dashboard
-- File: sql/02_load_sample_data.sql
-- Purpose: Load the generated sample dataset from data/csv into the warehouse.
-- Generate the CSVs first:  python src/generate_sample_data.py
-- Adjust the folder path below to your local checkout.

USE saas_revenue_dw;

SET FOREIGN_KEY_CHECKS = 0;

LOAD DATA LOCAL INFILE '/absolute/path/data/csv/dim_region.csv'
INTO TABLE dim_region
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 ROWS
(region, country, sales_team);

LOAD DATA LOCAL INFILE '/absolute/path/data/csv/dim_channel.csv'
INTO TABLE dim_channel
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 ROWS
(channel, channel_type);

LOAD DATA LOCAL INFILE '/absolute/path/data/csv/dim_plan.csv'
INTO TABLE dim_plan
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 ROWS
(plan_name, plan_tier, billing_frequency, list_price_monthly);

LOAD DATA LOCAL INFILE '/absolute/path/data/csv/dim_customer.csv'
INTO TABLE dim_customer
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 ROWS
(customer_id, customer_name, signup_date, segment, industry, @region, @channel)
SET region_key  = (SELECT region_key  FROM dim_region  WHERE region  = @region),
    channel_key = (SELECT channel_key FROM dim_channel WHERE channel = @channel);

LOAD DATA LOCAL INFILE '/absolute/path/data/csv/fact_mrr_movements.csv'
INTO TABLE fact_mrr_movements
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n' IGNORE 1 ROWS
(@date_key, @customer_id, @plan_name, new_mrr, expansion_mrr, contraction_mrr,
 churn_mrr, mrr_balance, is_active)
SET date_key     = CAST(@date_key AS UNSIGNED),
    customer_key = (SELECT customer_key FROM dim_customer WHERE customer_id = @customer_id),
    plan_key     = (SELECT plan_key     FROM dim_plan     WHERE plan_name   = @plan_name),
    region_key   = (SELECT region_key  FROM dim_customer WHERE customer_id = @customer_id),
    channel_key  = (SELECT channel_key FROM dim_customer WHERE customer_id = @customer_id);

SET FOREIGN_KEY_CHECKS = 1;

-- Validation: row counts and totals per table.
SELECT 'dim_customer' AS table_name, COUNT(*) AS rows_loaded FROM dim_customer
UNION ALL SELECT 'dim_plan', COUNT(*) FROM dim_plan
UNION ALL SELECT 'dim_region', COUNT(*) FROM dim_region
UNION ALL SELECT 'dim_channel', COUNT(*) FROM dim_channel
UNION ALL SELECT 'dim_date', COUNT(*) FROM dim_date
UNION ALL SELECT 'fact_mrr_movements', COUNT(*) FROM fact_mrr_movements;

SELECT ROUND(SUM(mrr_balance), 2) AS total_mrr_all_rows FROM fact_mrr_movements;
