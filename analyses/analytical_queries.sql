-- MetroEats Milestone 3: analytical queries against the dbt star schema
-- Dataset: aly-6600-mini-project-1.metroeats_dbt (BigQuery)
-- Revenue queries use delivered orders only and exclude the 62 lines flagged
-- is_quantity_suspect (quantity = 99), which would otherwise dominate rankings.


-- Q1: Within each cuisine, which three branches lead delivered gross sales,
--     and what share of the cuisine's sales does each one take?
--     (CTE + RANK; the share uses a windowed SUM over the same partition)
WITH branch_sales AS (
    SELECT
        r.cuisine,
        r.restaurant_name,
        r.city,
        COUNT(DISTINCT f.order_id)  AS delivered_orders,
        SUM(f.gross_amount)         AS gross_sales
    FROM `aly-6600-mini-project-1.metroeats_dbt.fct_order_lines` AS f
    JOIN `aly-6600-mini-project-1.metroeats_dbt.dim_restaurant`  AS r
        ON r.restaurant_key = f.restaurant_key
    WHERE f.order_status = 'delivered'
      AND NOT f.is_quantity_suspect
    GROUP BY r.cuisine, r.restaurant_name, r.city
)
SELECT
    cuisine,
    restaurant_name,
    city,
    delivered_orders,
    gross_sales,
    RANK() OVER (PARTITION BY cuisine ORDER BY gross_sales DESC)            AS rank_in_cuisine,
    ROUND(100 * gross_sales / SUM(gross_sales) OVER (PARTITION BY cuisine), 1) AS pct_of_cuisine
FROM branch_sales
QUALIFY rank_in_cuisine <= 3
ORDER BY cuisine, rank_in_cuisine;


-- Q2: How did delivered gross sales trend by month? Show a year-to-date
--     running total (resets each January) and a 3-month moving average.
--     (CTE + SUM OVER with ORDER BY + AVG OVER with a 3-row frame)
WITH monthly AS (
    SELECT
        d.year_num,
        d.month_num,
        d.year_month,
        COUNT(DISTINCT f.order_id)  AS delivered_orders,
        SUM(f.gross_amount)         AS gross_sales
    FROM `aly-6600-mini-project-1.metroeats_dbt.fct_order_lines` AS f
    JOIN `aly-6600-mini-project-1.metroeats_dbt.dim_date`        AS d
        ON d.date_key = f.date_key
    WHERE f.order_status = 'delivered'
      AND NOT f.is_quantity_suspect
    GROUP BY d.year_num, d.month_num, d.year_month
)
SELECT
    year_month,
    delivered_orders,
    gross_sales,
    SUM(gross_sales) OVER (
        PARTITION BY year_num ORDER BY month_num
        ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW
    )                                                   AS ytd_gross_sales,
    ROUND(AVG(gross_sales) OVER (
        ORDER BY year_num, month_num
        ROWS BETWEEN 2 PRECEDING AND CURRENT ROW
    ), 2)                                               AS moving_avg_3m
FROM monthly
ORDER BY year_num, month_num;


-- Q3: For each loyalty tier (the tier held when the order was placed), how
--     did the average recorded tip per delivered order change from the
--     previous quarter? Tip coverage is shown because NULL tips are unknown.
--     (CTE + LAG; reads fct_orders because tips exist only at order grain)
WITH quarterly AS (
    SELECT
        c.loyalty_tier,
        d.year_num,
        d.quarter_num,
        CONCAT(CAST(d.year_num AS STRING), '-Q', CAST(d.quarter_num AS STRING)) AS year_quarter,
        COUNT(*)                    AS delivered_orders,
        COUNT(o.tip_amount)         AS orders_with_tip,
        ROUND(AVG(o.tip_amount), 2) AS avg_tip          -- NULLs skipped, recorded $0 kept
    FROM `aly-6600-mini-project-1.metroeats_dbt.fct_orders`   AS o
    JOIN `aly-6600-mini-project-1.metroeats_dbt.dim_customer` AS c
        ON c.customer_key = o.customer_key
    JOIN `aly-6600-mini-project-1.metroeats_dbt.dim_date`     AS d
        ON d.date_key = o.date_key
    WHERE o.order_status = 'delivered'
    GROUP BY c.loyalty_tier, d.year_num, d.quarter_num
)
SELECT
    loyalty_tier,
    year_quarter,
    delivered_orders,
    ROUND(100 * orders_with_tip / delivered_orders, 1)                  AS tip_coverage_pct,
    avg_tip,
    LAG(avg_tip) OVER (PARTITION BY loyalty_tier ORDER BY year_num, quarter_num)   AS prev_q_avg_tip,
    ROUND(avg_tip - LAG(avg_tip) OVER (
        PARTITION BY loyalty_tier ORDER BY year_num, quarter_num), 2)   AS change_vs_prev_q
FROM quarterly
ORDER BY loyalty_tier, year_num, quarter_num;
