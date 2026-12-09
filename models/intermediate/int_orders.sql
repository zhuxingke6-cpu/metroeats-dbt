-- int_orders: rolls the line extract up to one row per order.
-- The tip is repeated on every line of an order, so summing it at line grain
-- gives $12,702.50 instead of $6,587.50. Taking it once per order here is what
-- makes tip_amount additive (M1 Prediction, M2 Evolution Note #1).
-- assert_order_header_is_constant guarantees ANY_VALUE picks the only value.

with lines as (

    select * from {{ ref('stg_orders') }}

)

select
    order_id,
    any_value(order_ts)             as order_ts,
    any_value(customer_id)          as customer_id,
    any_value(restaurant_id)        as restaurant_id,
    any_value(driver_id)            as driver_id,
    any_value(payment_method)       as payment_method,
    any_value(order_status)         as order_status,
    any_value(order_tip)            as tip_amount,      -- NULL = tip not recorded
    count(*)                        as line_count,
    sum(quantity)                   as item_quantity,
    sum(line_total)                 as gross_amount
from lines
group by order_id
