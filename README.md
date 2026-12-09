# MetroEats dbt project (ALY 6600 Final Project, Milestone 3)

Star schema for the MetroEats food-delivery marketplace, built with dbt Core 1.12 on BigQuery
(project `aly-6600-mini-project-1`).

- Raw: `metroeats_raw` (5 CSVs from `data/`, every column STRING)
- Models: `metroeats_dbt`
- Snapshot: `metroeats_snapshots.snap_customers`

## Layers

| Layer | Materialization | Models | Job |
|---|---|---|---|
| staging | view | `stg_orders`, `stg_customers`, `stg_restaurants`, `stg_menu_items`, `stg_drivers` | cast, trim, fix casing. Only layer that calls `source()` |
| snapshot | table | `snap_customers` | SCD Type 2, check strategy on `loyalty_tier, zip, city, state` |
| intermediate | view | `int_order_lines`, `int_orders`, `int_customer_versions`, `int_restaurants` | line numbers, order roll-up (tip once per order), SCD versions + keys, brand flattening |
| marts | table | `fct_order_lines`, `fct_orders`, `dim_customer`, `dim_restaurant`, `dim_item`, `dim_driver`, `dim_date` | thin selects and surrogate-key lookups |

Grain of `fct_order_lines`: one row per order line item. `fct_orders` holds the order-level tip
(one row per order) so tips are never double counted.

## Run

```
python scripts/load_raw.py          # load CSVs into metroeats_raw
dbt build                           # staging -> snapshot -> intermediate -> marts -> 47 tests
```

`dbt build` runs in DAG order. With separate commands, run `dbt run -s staging` before the first
`dbt snapshot` (the snapshot reads `stg_customers`).

## SCD Type 2 demo

```
dbt snapshot                                          # baseline
python scripts/run_sql.py scripts/simulate_tier_change.sql   # customer 3: Silver -> Gold
dbt snapshot && dbt run                               # closes key 3, opens key 201
```

Existing order lines keep `customer_key = 3` (Silver); only orders after the change get key 201.

## Other files

- `analyses/analytical_queries.sql`: three window-function queries against the marts
- `tests/`: four custom business-rule tests (header consistency, line amounts, SCD chain, reconciliation)
- `profiles.yml` is not in the repo (OAuth via `gcloud auth application-default login`)
