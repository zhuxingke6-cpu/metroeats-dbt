-- fct_orders: companion fact at order grain (one row per order).
-- Holds the order-level tip, which cannot be stored on fct_order_lines
-- without double counting. Shares the same conformed dimensions.

with orders as (

    select * from {{ ref('int_orders') }}

)

select
    orders.order_id,                                -- PK + DD
    cast(format_date('%Y%m%d', date(orders.order_ts)) as int64) as date_key,
    c.customer_key,
    r.restaurant_key,
    d.driver_key,
    orders.order_status,                            -- DD
    orders.payment_method,                          -- DD
    orders.order_ts,
    orders.line_count,
    orders.item_quantity,
    orders.gross_amount,
    orders.tip_amount
from orders
left join {{ ref('dim_customer') }} as c
    on  c.customer_id = orders.customer_id
    and orders.order_ts >= c.effective_from
    and orders.order_ts <  c.effective_to
left join {{ ref('dim_restaurant') }} as r
    on r.restaurant_id = orders.restaurant_id
left join {{ ref('dim_driver') }} as d
    on d.driver_id = orders.driver_id
