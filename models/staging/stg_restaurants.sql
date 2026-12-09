-- stg_restaurants: restaurant master, cleaned and typed.
-- IDs 41/42 are kept; duplicate handling is a business rule, done in intermediate.

with source as (

    select * from {{ source('metroeats_raw', 'restaurants') }}

)

select
    cast(restaurant_id as int64)                    as restaurant_id,
    trim(restaurant_name)                           as restaurant_name,  -- drops "nonna's kitchen " trailing space
    case when upper(trim(cuisine)) = 'BBQ' then 'BBQ'
         else initcap(trim(cuisine)) end            as cuisine,          -- 'sushi' -> 'Sushi'
    trim(zip)                                       as zip,
    trim(city)                                      as city,
    upper(trim(state))                              as state,
    cast(commission_rate as numeric)                as commission_rate,
    trim(is_active) = '1'                           as is_active
from source
