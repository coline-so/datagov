-- CTP 4 - Exercise 2: ShopFast access policy (run as shopfast_admin after 00_setup_analytics.sql)
--   docker exec -i shopfast-db psql -U shopfast_admin -d shopfast < rbac.sql
-- Principle: least privilege. Rights are granted to JOBS (group roles), never to people.
-- The masking rules below are the ones written in classification_matrix.csv.

-- 1. Group roles = jobs, not people
DO $$ BEGIN
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'analyst')      THEN CREATE ROLE analyst NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'marketing')    THEN CREATE ROLE marketing NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'data_science') THEN CREATE ROLE data_science NOLOGIN; END IF;
  IF NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'support_fr')   THEN CREATE ROLE support_fr NOLOGIN; END IF;
END $$;
GRANT analyst TO ana; GRANT marketing TO mkt; GRANT data_science TO ds; GRANT support_fr TO sup_fr;

-- 2. Nobody but the admin can read the raw layer; the 4 jobs may enter the analytics schema
--    (entering a schema is not reading its tables: every table still needs its own GRANT)
REVOKE ALL ON SCHEMA raw FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA raw FROM PUBLIC;
ALTER DEFAULT PRIVILEGES IN SCHEMA raw REVOKE ALL ON TABLES FROM PUBLIC;
REVOKE ALL ON ALL TABLES IN SCHEMA analytics FROM PUBLIC;
GRANT USAGE ON SCHEMA analytics TO analyst, marketing, data_science, support_fr;

-- 3. Analysts: masked customers (initial, c***@domain, birth decade) + orders
CREATE OR REPLACE VIEW analytics.v_customers_masked AS
SELECT customer_id,
       left(first_name, 1) || '.'                              AS first_initial,
       regexp_replace(email, '^(.).*(@.*)$', '\1***\2')        AS email_masked,
       country_code,
       loyalty_tier,
       (birth_year / 10) * 10                                  AS birth_decade
FROM analytics.customers;
GRANT SELECT ON analytics.v_customers_masked TO analyst;
GRANT SELECT ON analytics.orders TO analyst;

-- 4. Marketing: only customers who consented, only what an email campaign needs (4 columns)
CREATE OR REPLACE VIEW analytics.v_marketing_audience AS
SELECT customer_id, first_name, email, loyalty_tier
FROM analytics.customers
WHERE has_marketing_consent;
GRANT SELECT ON analytics.v_marketing_audience TO marketing;

-- 5. Data science: pseudonymised features. The id is replaced by a SALTED hash.
CREATE OR REPLACE VIEW analytics.v_ds_churn_features AS
SELECT encode(sha256(convert_to(c.customer_id::text || ':shopfast-ctp4-training-salt', 'UTF8')), 'hex') AS customer_pseudo_id,
       c.country_code,
       c.loyalty_tier,
       count(o.order_id)                                              AS n_orders,
       count(o.order_id) FILTER (WHERE o.status = 'cancelled')        AS n_cancelled,
       coalesce(sum(o.total_amount_eur) FILTER (WHERE o.status <> 'cancelled'), 0) AS total_spent_eur,
       max(o.order_date)                                              AS last_order_date
FROM analytics.customers c
LEFT JOIN analytics.orders o USING (customer_id)
GROUP BY c.customer_id, c.country_code, c.loyalty_tier;
GRANT SELECT ON analytics.v_ds_churn_features TO data_science;

-- 6. Support France: 5 columns, French customers only
--    column-level GRANT (no email, no birth year, no address) + row-level security on the rows
GRANT SELECT (customer_id, first_name, last_name, phone, country_code) ON analytics.customers TO support_fr;
ALTER TABLE analytics.customers ENABLE ROW LEVEL SECURITY;
DROP POLICY IF EXISTS support_fr_french_customers ON analytics.customers;
CREATE POLICY support_fr_french_customers ON analytics.customers
    FOR SELECT TO support_fr USING (country_code = 'FR');
-- the table owner (shopfast_admin) and the views it owns are not affected by the policy,
-- so analysts and marketing still read all rows through their views.
