-- fct_order_lines: the central fact. Grain: one row per order line item.
-- Keys are surrogate keys only; order_id, line_no, order_status and
-- payment_method are degenerate dimensions (DD).
-- customer_key is the customer VERSION valid when the order was placed.

with lines as (

    select * from {{ ref('int_order_lines') }}

)

select
    lines.order_id * 100 + lines.line_no            as order_line_key,
    lines.order_id,                                 -- DD
    lines.line_no,                                  -- DD
    cast(format_date('%Y%m%d', date(lines.order_ts)) as int64) as date_key,
    c.customer_key,
    r.restaurant_key,
    i.item_key,
    d.driver_key,
    lines.order_status,                             -- DD
    lines.payment_method,                           -- DD
    lines.order_ts,
    lines.quantity,
    lines.unit_price,
    lines.gross_amount,
    lines.discount_amount,
    lines.net_amount,
    lines.is_quantity_suspect
from lines
left join {{ ref('dim_customer') }} as c
    on  c.customer_id = lines.customer_id
    and lines.order_ts >= c.effective_from
    and lines.order_ts <  c.effective_to
left join {{ ref('dim_restaurant') }} as r
    on r.restaurant_id = lines.restaurant_id
left join {{ ref('dim_item') }} as i
    on i.item_id = lines.item_id
left join {{ ref('dim_driver') }} as d
    on d.driver_id = lines.driver_id
