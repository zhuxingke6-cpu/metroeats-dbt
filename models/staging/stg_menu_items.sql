-- stg_menu_items: menu catalog. The catalog's restaurant_id is not carried
-- forward: it contradicts the order's restaurant on 4,883 of 5,011 lines
-- (M1 Observation 3), so item -> restaurant is not used as a hierarchy.

with source as (

    select * from {{ source('metroeats_raw', 'menu_items') }}

)

select
    cast(item_id as int64)              as item_id,
    trim(item_name)                     as item_name,
    initcap(trim(item_category))        as item_category,
    cast(base_price as numeric)         as base_price
from source
