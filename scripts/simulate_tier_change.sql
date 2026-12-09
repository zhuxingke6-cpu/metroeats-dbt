-- SCD Type 2 demo (simulated next extract).
-- The export only holds each customer's current tier, so this stands in for
-- the next day's file: customer 3 (Max Jones) is upgraded Silver -> Gold.
-- Run order: dbt snapshot (baseline) -> this script -> dbt snapshot -> dbt run.
UPDATE `aly-6600-mini-project-1.metroeats_raw.customers`
SET loyalty_tier = 'Gold'
WHERE customer_id = '3';
