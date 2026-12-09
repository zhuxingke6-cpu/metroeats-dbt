-- dim_driver: one row per driver. Inactive drivers stay: they delivered past orders.

select
    row_number() over (order by driver_id)  as driver_key,
    driver_id,
    driver_name,
    vehicle_type,
    region,
    hire_date,
    extract(year from hire_date)            as hire_year,
    driver_status
from {{ ref('stg_drivers') }}
