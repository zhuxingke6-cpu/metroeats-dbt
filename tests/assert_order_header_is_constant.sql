-- Custom test: order-level fields must be identical on every line of an order.
-- Why: int_orders takes ANY_VALUE of tip, status, payment, customer, restaurant,
-- driver and time. If a future extract puts different tips on two lines of one
-- order, ANY_VALUE would pick one at random and fct_orders tip totals would be
-- wrong with no error. Fails (returns rows) for any order that disagrees.

select
    order_id
from {{ ref('stg_orders') }}
group by order_id
having count(distinct order_ts) > 1
    or count(distinct customer_id) > 1
    or count(distinct restaurant_id) > 1
    or count(distinct driver_id) > 1
    or count(distinct payment_method) > 1
    or count(distinct order_status) > 1
    or count(distinct coalesce(cast(order_tip as string), 'NULL')) > 1
