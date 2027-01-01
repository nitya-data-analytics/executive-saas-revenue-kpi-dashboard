-- Project: Executive SaaS & Revenue KPI Dashboard
-- File: sql/01_create_star_schema.sql
-- Purpose: Star schema for MRR analytics. Grain of the fact table is
--          one row per customer, per month, per plan, per MRR movement.

CREATE DATABASE IF NOT EXISTS saas_revenue_dw
  DEFAULT CHARACTER SET utf8mb4
  DEFAULT COLLATE utf8mb4_0900_ai_ci;

USE saas_revenue_dw;

DROP TABLE IF EXISTS fact_mrr_movements;
DROP TABLE IF EXISTS dim_customer;
DROP TABLE IF EXISTS dim_plan;
DROP TABLE IF EXISTS dim_region;
DROP TABLE IF EXISTS dim_channel;
DROP TABLE IF EXISTS dim_date;

-- ---------------------------------------------------------------------------
-- Dimensions
-- ---------------------------------------------------------------------------
CREATE TABLE dim_date (
    date_key     INT          NOT NULL,          -- YYYYMM
    full_date    DATE         NOT NULL,          -- first day of month
    year         SMALLINT     NOT NULL,
    quarter      TINYINT      NOT NULL,
    month        TINYINT      NOT NULL,
    month_name   VARCHAR(12)  NOT NULL,
    year_month   CHAR(7)      NOT NULL,          -- 2024-01
    PRIMARY KEY (date_key)
) ENGINE = InnoDB;

CREATE TABLE dim_region (
    region_key   INT          NOT NULL AUTO_INCREMENT,
    region       VARCHAR(50)  NOT NULL,
    country      VARCHAR(50)  NOT NULL,
    sales_team   VARCHAR(50)  NOT NULL,
    PRIMARY KEY (region_key),
    UNIQUE KEY uq_region (region, country)
) ENGINE = InnoDB;

CREATE TABLE dim_channel (
    channel_key   INT          NOT NULL AUTO_INCREMENT,
    channel       VARCHAR(50)  NOT NULL,
    channel_type  VARCHAR(30)  NOT NULL,          -- Inbound, Outbound, Partner, Self-Serve
    PRIMARY KEY (channel_key),
    UNIQUE KEY uq_channel (channel)
) ENGINE = InnoDB;

CREATE TABLE dim_plan (
    plan_key            INT           NOT NULL AUTO_INCREMENT,
    plan_name           VARCHAR(50)   NOT NULL,
    plan_tier           VARCHAR(20)   NOT NULL,   -- Starter, Growth, Scale, Enterprise
    billing_frequency   VARCHAR(20)   NOT NULL,   -- Monthly, Annual
    list_price_monthly  DECIMAL(10,2) NOT NULL,
    PRIMARY KEY (plan_key),
    UNIQUE KEY uq_plan (plan_name)
) ENGINE = InnoDB;

CREATE TABLE dim_customer (
    customer_key    INT          NOT NULL AUTO_INCREMENT,
    customer_id     VARCHAR(20)  NOT NULL,        -- source system identifier
    customer_name   VARCHAR(100) NOT NULL,
    region_key      INT          NOT NULL,
    channel_key     INT          NOT NULL,
    signup_date     DATE         NOT NULL,
    segment         VARCHAR(30)  NOT NULL,        -- SMB, Mid-Market, Enterprise
    industry        VARCHAR(50)  NOT NULL,
    PRIMARY KEY (customer_key),
    UNIQUE KEY uq_customer_id (customer_id),
    KEY ix_customer_region (region_key),
    KEY ix_customer_channel (channel_key),
    CONSTRAINT fk_customer_region  FOREIGN KEY (region_key)  REFERENCES dim_region (region_key),
    CONSTRAINT fk_customer_channel FOREIGN KEY (channel_key) REFERENCES dim_channel (channel_key)
) ENGINE = InnoDB;

-- ---------------------------------------------------------------------------
-- Fact table
--   new_mrr         = first month a customer is billed on a plan
--   expansion_mrr   = positive change from upgrades or seat growth
--   contraction_mrr = negative change from downgrades or seat reductions (stored positive)
--   churn_mrr       = MRR lost when a subscription ends (stored positive)
--   mrr_balance     = the customer's MRR on that plan for that month
-- ---------------------------------------------------------------------------
CREATE TABLE fact_mrr_movements (
    movement_key     BIGINT        NOT NULL AUTO_INCREMENT,
    date_key         INT           NOT NULL,
    customer_key     INT           NOT NULL,
    plan_key         INT           NOT NULL,
    region_key       INT           NOT NULL,
    channel_key      INT           NOT NULL,
    new_mrr          DECIMAL(12,2) NOT NULL DEFAULT 0,
    expansion_mrr    DECIMAL(12,2) NOT NULL DEFAULT 0,
    contraction_mrr  DECIMAL(12,2) NOT NULL DEFAULT 0,
    churn_mrr        DECIMAL(12,2) NOT NULL DEFAULT 0,
    mrr_balance      DECIMAL(12,2) NOT NULL DEFAULT 0,
    is_active        TINYINT(1)    NOT NULL DEFAULT 1,
    PRIMARY KEY (movement_key),
    KEY ix_fact_date (date_key),
    KEY ix_fact_customer (customer_key),
    KEY ix_fact_plan (plan_key),
    CONSTRAINT fk_fact_date     FOREIGN KEY (date_key)     REFERENCES dim_date (date_key),
    CONSTRAINT fk_fact_customer FOREIGN KEY (customer_key) REFERENCES dim_customer (customer_key),
    CONSTRAINT fk_fact_plan     FOREIGN KEY (plan_key)     REFERENCES dim_plan (plan_key),
    CONSTRAINT fk_fact_region   FOREIGN KEY (region_key)   REFERENCES dim_region (region_key),
    CONSTRAINT fk_fact_channel  FOREIGN KEY (channel_key)  REFERENCES dim_channel (channel_key)
) ENGINE = InnoDB;

-- Populate the date dimension for 2024-01 through 2025-12.
INSERT INTO dim_date (date_key, full_date, year, quarter, month, month_name, year_month)
WITH RECURSIVE months AS (
    SELECT DATE('2024-01-01') AS d
    UNION ALL
    SELECT DATE_ADD(d, INTERVAL 1 MONTH) FROM months WHERE d < DATE('2025-12-01')
)
SELECT
    CAST(DATE_FORMAT(d, '%Y%m') AS UNSIGNED),
    d,
    YEAR(d),
    QUARTER(d),
    MONTH(d),
    MONTHNAME(d),
    DATE_FORMAT(d, '%Y-%m')
FROM months;
