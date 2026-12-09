-- Custom business-rule test on the fact's measures.
-- quantity and gross_amount must be > 0, gross must equal unit_price x quantity
-- (true for all 5,011 source lines), and a known discount can't be negative or
-- exceed the line. A broken cast or a refund line entered as a negative would
-- otherwise flow straight into gross and net sales.

select
    order_line_key,
    quantity,
    unit_price,
    gross_amount,
    discount_amount
from {{ ref('fct_order_lines') }}
where quantity <= 0
   or gross_amount <= 0
   or abs(gross_amount - unit_price * quantity) > 0.01
   or discount_amount < 0
   or discount_amount > gross_amount
