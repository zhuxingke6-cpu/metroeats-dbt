-- dim_item: one row per menu item. Category comes from the catalog (clean),
-- not from the order extract (15 casing variants).

select
    row_number() over (order by item_id)            as item_key,
    item_id,
    item_name,
    item_category,
    case when item_category = 'Drink' then 'Beverage'
         else 'Food' end                            as category_group,
    base_price,
    case when base_price < 8  then 'Under $8'
         when base_price < 15 then '$8-$15'
         else '$15+' end                            as price_band
from {{ ref('stg_menu_items') }}
