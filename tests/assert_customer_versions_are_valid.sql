-- Custom SCD Type 2 test on dim_customer.
-- Each customer needs exactly one current version, and versions must chain
-- with no gap or overlap (next effective_from = this effective_to).
-- An overlap makes the fact's point-in-time join match two versions, which
-- duplicates order lines; a gap leaves orders with a NULL customer_key.

with v as (

    select
        customer_id,
        customer_key,
        effective_from,
        effective_to,
        is_current,
        lead(effective_from) over (
            partition by customer_id order by effective_from
        ) as next_from
    from {{ ref('dim_customer') }}

),

bad_chain as (

    select customer_id, 'gap or overlap' as problem
    from v
    where effective_from >= effective_to
       or (next_from is not null and next_from != effective_to)

),

bad_current as (

    select customer_id, 'current versions <> 1' as problem
    from v
    group by customer_id
    having countif(is_current) != 1

)

select * from bad_chain
union all
select * from bad_current
