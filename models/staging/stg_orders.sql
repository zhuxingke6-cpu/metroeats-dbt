-- stg_orders: one row per raw order line. Clean and cast only.
-- Customer/restaurant/item descriptors repeated on the extract are dropped:
-- the master tables are the source of truth for those (M1 Observation 2).

with source as (

    select * from {{ source('metroeats_raw', 'orders') }}

)

select
    cast(order_id as int64)                         as order_id,
    cast(order_datetime as timestamp)               as order_ts,
    cast(customer_id as int64)                      as customer_id,
    cast(restaurant_id as int64)                    as restaurant_id,
    cast(driver_id as int64)                        as driver_id,
    cast(item_id as int64)                          as item_id,
    cast(unit_price as numeric)                     as unit_price,
    cast(quantity as int64)                         as quantity,
    cast(line_total as numeric)                     as line_total,
    -- blank = unknown, kept as NULL (not 0) per M1 Observation 1
    cast(nullif(trim(discount), '') as numeric)     as discount,
    -- order-level value repeated on every line of the order
    cast(nullif(trim(tip), '') as numeric)          as order_tip,
    lower(trim(payment_method))                     as payment_method,  -- 5 spellings -> 3
    lower(trim(order_status))                       as order_status     -- 5 spellings -> 2
from source
