{#
  SCD Type 2 history for customers.

  Strategy = check: the customer export has no updated_at column, so dbt
  compares the Type 2 columns on every run instead of trusting a timestamp.
  check_cols = only the attributes declared Type 2 (loyalty tier + address).
  A name, email or phone change does NOT open a new version; those are
  Type 1 and are overwritten in dim_customer.
#}
{% snapshot snap_customers %}

{{
    config(
      target_schema='metroeats_snapshots',
      unique_key='customer_id',
      strategy='check',
      check_cols=['loyalty_tier', 'zip', 'city', 'state'],
      dbt_valid_to_current="timestamp('9999-12-31')"
    )
}}

select * from {{ ref('stg_customers') }}

{% endsnapshot %}
