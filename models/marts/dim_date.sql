-- dim_date: one row per calendar day covering the order history (2024-2025).

select
    cast(format_date('%Y%m%d', d) as int64)     as date_key,
    d                                           as full_date,
    format_date('%A', d)                        as day_name,
    extract(dayofweek from d)                   as day_of_week,     -- 1 = Sunday
    extract(dayofweek from d) in (1, 7)         as is_weekend,
    extract(isoweek from d)                     as week_of_year,
    extract(month from d)                       as month_num,
    format_date('%B', d)                        as month_name,
    format_date('%Y-%m', d)                     as year_month,
    extract(quarter from d)                     as quarter_num,
    extract(year from d)                        as year_num
from unnest(generate_date_array('2024-01-01', '2025-12-31')) as d
