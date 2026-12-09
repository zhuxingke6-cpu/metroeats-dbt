-- Custom reconciliation test: the marts must keep every source line and dollar.
-- Line count and gross sales in fct_order_lines must equal stg_orders, and
-- total tips in fct_orders must equal the tip counted once per order.
-- Fan-out from a bad dimension join, or a dropped line, changes these totals
-- without failing any key test.

with src as (

    select count(*) as lines, sum(line_total) as gross
    from {{ ref('stg_orders') }}

),

src_tip as (

    select sum(tip) as tips
    from (
        select order_id, max(order_tip) as tip
        from {{ ref('stg_orders') }}
        group by order_id
    )

),

fct as (

    select count(*) as lines, sum(gross_amount) as gross
    from {{ ref('fct_order_lines') }}

),

fct_tip as (

    select sum(tip_amount) as tips
    from {{ ref('fct_orders') }}

)

select *
from src, fct, src_tip, fct_tip
where src.lines != fct.lines
   or src.gross != fct.gross
   or src_tip.tips != fct_tip.tips
