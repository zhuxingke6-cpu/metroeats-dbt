-- int_order_lines: the fact grain (one row per order line) with its key and
-- derived measures.
--   * line_no: (order_id, item_id) is not unique (23 repeats), so lines are
--     numbered within each order (M1 Observation 2). Repeats are kept.
--   * net_amount stays NULL when the discount is unknown (M1 Observation 1).
--   * the order-level tip is NOT carried here; it lives in int_orders.

with lines as (

    select * from {{ ref('stg_orders') }}

)

select
    order_id,
    row_number() over (
        partition by order_id
        order by item_id, quantity, discount
    )                                           as line_no,
    order_ts,
    customer_id,
    restaurant_id,
    driver_id,
    item_id,
    payment_method,
    order_status,
    quantity,
    unit_price,
    line_total                                  as gross_amount,
    discount                                    as discount_amount,
    line_total - discount                       as net_amount,      -- NULL if discount unknown
    quantity = 99                               as is_quantity_suspect  -- 62 lines, flagged not deleted
from lines
