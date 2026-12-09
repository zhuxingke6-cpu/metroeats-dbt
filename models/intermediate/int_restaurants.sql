-- int_restaurants: flattens the brand hierarchy and flags likely re-entries.
--   * brand_name: "Nonna's Kitchen #3" -> "Nonna's Kitchen". Brand -> branch is
--     flattened into dim_restaurant instead of a separate brand table.
--   * is_possible_duplicate: IDs 41/42 match 1/2 on case-folded name and cuisine
--     but have a different ZIP/city. M1 Observation 3 said to confirm branch
--     identity before merging, and no order uses 41/42, so they are kept as
--     separate rows and flagged rather than merged.

with restaurants as (

    select
        *,
        lower(regexp_replace(restaurant_name, r'\s*#\d+$', ''))     as brand_match_key,
        regexp_replace(restaurant_name, r'\s*#\d+$', '')            as brand_label
    from {{ ref('stg_restaurants') }}

)

select
    restaurant_id,
    restaurant_name,
    first_value(brand_label) over (
        partition by brand_match_key order by restaurant_id
    )                                                               as brand_name,
    cuisine,
    zip,
    city,
    state,
    commission_rate,
    is_active,
    count(*) over (
        partition by lower(restaurant_name), lower(cuisine)
    ) > 1
    and restaurant_id > min(restaurant_id) over (
        partition by lower(restaurant_name), lower(cuisine)
    )                                                               as is_possible_duplicate
from restaurants
