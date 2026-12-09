-- dim_customer: SCD Type 2 customer dimension (one row per customer version).
-- Type 2: loyalty_tier, zip, city, state. Type 1: names, email, phone. Type 0: signup_date.

select
    customer_key,
    customer_id,
    version_no,
    first_name,
    last_name,
    full_name,
    email,
    phone,
    zip,
    city,
    state,
    loyalty_tier,
    signup_date,
    effective_from,
    effective_to,
    is_current
from {{ ref('int_customer_versions') }}
