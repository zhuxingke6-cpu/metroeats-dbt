-- int_customer_versions: turns snapshot rows into dimension versions.
--   * customer_key: assigned in order of (dbt_valid_from, customer_id). The
--     snapshot is append-only, so existing keys never move; a new version gets
--     the next number.
--   * effective_from of a customer's FIRST version is backdated to the earlier
--     of signup_date and first order: 1,155 orders predate signup (M1), and
--     the snapshot only started recording today, so without this the 2024
--     orders would find no version to join to.
--   * Type 1 attributes (name, email, phone) are taken from the current source
--     row and applied to every version (overwrite, no history).

with snap as (

    select * from {{ ref('snap_customers') }}

),

first_order as (

    select customer_id, min(order_ts) as first_order_ts
    from {{ ref('stg_orders') }}
    group by customer_id

),

current_t1 as (

    select customer_id, first_name, last_name, email, phone
    from {{ ref('stg_customers') }}

),

versions as (

    select
        snap.*,
        row_number() over (
            partition by snap.customer_id order by snap.dbt_valid_from
        )                                           as version_no
    from snap

)

select
    row_number() over (
        order by v.dbt_valid_from, v.customer_id
    )                                               as customer_key,
    v.customer_id,
    v.version_no,
    t1.first_name,
    t1.last_name,
    concat(t1.first_name, ' ', t1.last_name)        as full_name,
    t1.email,
    t1.phone,
    v.zip,
    v.city,
    v.state,
    v.loyalty_tier,
    v.signup_date,
    case
        when v.version_no = 1 then least(
            timestamp(v.signup_date),
            coalesce(fo.first_order_ts, timestamp(v.signup_date))
        )
        else v.dbt_valid_from
    end                                             as effective_from,
    v.dbt_valid_to                                  as effective_to,
    v.dbt_valid_to = timestamp('9999-12-31')        as is_current
from versions as v
left join current_t1 as t1
    on t1.customer_id = v.customer_id
left join first_order as fo
    on fo.customer_id = v.customer_id
