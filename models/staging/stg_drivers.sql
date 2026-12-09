-- stg_drivers: delivery fleet, cleaned and typed.

with source as (

    select * from {{ source('metroeats_raw', 'drivers') }}

)

select
    cast(driver_id as int64)        as driver_id,
    trim(driver_name)               as driver_name,
    initcap(trim(vehicle_type))     as vehicle_type,
    initcap(trim(region))           as region,
    cast(hire_date as date)         as hire_date,
    initcap(trim(status))           as driver_status
from source
