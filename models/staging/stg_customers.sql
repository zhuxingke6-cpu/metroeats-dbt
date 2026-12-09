-- stg_customers: customer master, cleaned and typed. Feeds snap_customers.

with source as (

    select * from {{ source('metroeats_raw', 'customers') }}

)

select
    cast(customer_id as int64)              as customer_id,
    trim(first_name)                        as first_name,
    trim(last_name)                         as last_name,
    nullif(lower(trim(email)), '')          as email,   -- 20 blanks -> NULL
    nullif(trim(phone), '')                 as phone,   -- 41 blanks -> NULL
    trim(zip)                               as zip,     -- text, keeps leading zero
    trim(city)                              as city,
    upper(trim(state))                      as state,
    initcap(trim(loyalty_tier))             as loyalty_tier,
    cast(signup_date as date)               as signup_date
from source
