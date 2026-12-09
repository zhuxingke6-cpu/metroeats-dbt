-- dim_restaurant: one row per restaurant branch (restaurant_id). All Type 1.
-- Brand and location (zip -> city -> state) are flattened in; no snowflake.

select
    row_number() over (order by restaurant_id)  as restaurant_key,
    restaurant_id,
    restaurant_name,
    brand_name,
    cuisine,
    zip,
    city,
    state,
    commission_rate,
    is_active,
    is_possible_duplicate
from {{ ref('int_restaurants') }}
