# MetroEats analytics pipeline

ALY 6600 final project. Five CSV exports from the MetroEats food-delivery marketplace go into
BigQuery, dbt turns them into a star schema, and a Power BI report sits on top of the star schema.

```
data/*.csv ──load_raw.py──> metroeats_raw ──dbt──> metroeats_dbt (star schema) ──> Power BI
                                            └─────> metroeats_snapshots (SCD Type 2 history)
```

Contents: [1 Overview](#1-overview) · [2 Data sources](#2-data-sources) ·
[3 Dimensional model](#3-dimensional-model) · [4 SCD decisions](#4-scd-decisions) ·
[5 dbt pipeline](#5-dbt-pipeline) · [6 Testing](#6-testing-strategy) · [7 Dashboard](#7-dashboard) ·
[8 Assumptions and limitations](#8-assumptions-and-limitations) · [9 Setup](#9-setup)

## 1. Overview

**Business question.** How much did MetroEats really sell, which branches lead, and where are
orders and customers being lost?

**Main finding.** 46.5% of reported delivered gross comes from 55 order lines with quantity = 99,
which is almost certainly an entry error. Remove them and:
- monthly revenue is flat at about $6–7.5K, not spiking;
- the branch ranking changes a lot. Patty Palace drops from #4 to #27.

**Stack**
- BigQuery (US)
- dbt Core 1.12 with dbt-bigquery
- Power BI Desktop, saved as a Power BI project (PBIP) so the report is plain text in Git

**Repository layout**

| Path | What it holds |
|---|---|
| `data/` | the five source CSVs |
| `scripts/` | `load_raw.py` (CSV to BigQuery), `run_sql.py` (run a SQL file), `simulate_tier_change.sql` (SCD demo) |
| `models/` | `staging/`, `intermediate/`, `marts/` and their `.yml` tests |
| `snapshots/` | `snap_customers` (SCD Type 2) |
| `tests/` | four singular business-rule tests |
| `analyses/` | three window-function queries |
| `powerbi/` | the Power BI project: `MetroEats.pbip`, semantic model (TMDL) and report (PBIR) |
| `docs/` | ERD, DAG and dashboard images used in this README |
| `profiles.yml` | dbt connection. OAuth, no secrets; the project id comes from an environment variable |

## 2. Data sources

Five CSV exports in `data/`. They are loaded into `metroeats_raw` as-is, with every column STRING.

| File | Rows | Grain | Notes |
|---|---|---|---|
| `orders.csv` | 5,011 | one order line | 2,600 orders, Jan 2024 – 4 Feb 2025. Customer, restaurant and item names are repeated on every line |
| `customers.csv` | 200 | one customer | has `loyalty_tier` and address; no `updated_at` column |
| `restaurants.csv` | 42 | one branch | "Noodle Bar #2" style names (brand + branch number) |
| `menu_items.csv` | 150 | one menu item | |
| `drivers.csv` | 30 | one driver | |

Quality problems found in Milestone 1 (all handled in dbt, see sections 5 and 8):
- 5 spellings of `order_status`;
- mixed casing in `payment_method`;
- NULL discounts and tips;
- 62 lines with quantity = 99;
- 1,155 orders placed before the customer's signup date;
- restaurants 41 and 42 look like re-entries of 1 and 2.

## 3. Dimensional model

![ERD](docs/erd_star_schema.png)

| Table | Type | Grain | Rows |
|---|---|---|---|
| `fct_order_lines` | fact (transaction) | one order line | 5,011 |
| `fct_orders` | fact (companion) | one order; holds `tip_amount` | 2,600 |
| `dim_customer` | dimension, SCD Type 2 | one customer version | 200 + changes |
| `dim_restaurant` | dimension, Type 1 | one branch; `brand_name` flattened in | 42 |
| `dim_item` | dimension, Type 1 | one menu item; `category_group`, `price_band` | 150 |
| `dim_driver` | dimension, Type 1 | one driver | 30 |
| `dim_date` | dimension | one day, 2024-01-01 to 2025-12-31 | 731 |

- **Main fact.** `fct_order_lines`. The measures are `quantity`, `unit_price`, `gross_amount`, `discount_amount` and `net_amount`.
- **Why two facts.** The tip is recorded per order. Kept on the lines it would be counted 1.93× on average, so it lives in `fct_orders`.
- **Shared dimensions.** Both facts use the same customer, restaurant, driver and date dimensions.
- **Keys.** Surrogate keys are integers. Order and line numbers stay on the facts as degenerate dimensions.
- **No snowflaking.** Brand → branch and zip → city → state are flattened into `dim_restaurant`.

## 4. SCD decisions

| Dimension | Attribute(s) | Type | Why |
|---|---|---|---|
| customer | `loyalty_tier`, `zip`, `city`, `state` | **2** | tier and location at the time of the order matter for tier and city reports |
| customer | `first_name`, `last_name`, `email`, `phone` | 1 | corrections; no reporting value in history |
| restaurant, item, driver | all | 1 | no change history in the source; reports use current values |

How Type 2 works here:
- **Change detection.** `snap_customers` uses the dbt snapshot `check` strategy on the four Type 2 columns, because the export has no `updated_at`. A name or email change does not create a new version.
- **Surrogate keys.** `int_customer_versions` numbers versions by `(dbt_valid_from, customer_id)`. The snapshot is append-only, so existing keys never move.
- **First version.** Its `effective_from` is backdated to the earlier of the signup date and the customer's first order. Without that, the 2024 orders would find no version.
- **Joining facts to versions.** Facts pick the version where `effective_from <= order_ts < effective_to`. The open version ends at `9999-12-31`.

Demo (customer 3, Silver to Gold):
```
dbt snapshot
python scripts/run_sql.py scripts/simulate_tier_change.sql
dbt snapshot
dbt run
```
- Old orders keep the Silver version's key.
- Orders placed after the change would get the new Gold key.

## 5. dbt pipeline

![DAG](docs/dag_lineage.png)

| Layer | Materialized | Models | Job |
|---|---|---|---|
| staging | view | `stg_orders`, `stg_customers`, `stg_restaurants`, `stg_menu_items`, `stg_drivers` | cast types, trim, fix casing, map 5 status spellings to 2. Only layer that calls `source()` |
| snapshot | table | `snap_customers` | SCD Type 2 history (section 4) |
| intermediate | view | `int_order_lines`, `int_orders`, `int_customer_versions`, `int_restaurants` | line numbers, `is_quantity_suspect` flag, order roll-up (tip once), customer versions + keys, brand flattening |
| marts | table | 2 facts, 5 dimensions | thin selects and surrogate-key lookups, ready for BI |

- `dbt build` runs everything in DAG order: 16 models, 1 snapshot and 47 tests (64 nodes).
- Marts are tables so the dashboard and the window-function queries read stored results.
- `analyses/analytical_queries.sql` holds three window-function queries:
  - cuisine share and rank;
  - month-over-month change and running total;
  - tips by loyalty tier.
  Run `dbt compile -s analytical_queries` and use the SQL in `target/compiled/`.

## 6. Testing strategy

47 tests in total: 43 generic tests and 4 singular tests.

Every test has a `description` that says what would go wrong downstream if it failed. For example: "a duplicate order would count its tip twice".

| Where | What is tested | Why there |
|---|---|---|
| staging | `not_null`, `accepted_values` (status, payment method, tier), `relationships` to the masters | catch source surprises before anything is reshaped |
| intermediate | `unique` order_id in `int_orders` | the tip de-duplication depends on it |
| marts | `unique` + `not_null` on every key, `relationships` from the facts to every dimension, `accepted_values` on `order_status` | protects the grain and the joins the dashboard relies on |
| `tests/` | header fields constant within an order; line amounts valid (`gross = unit_price × quantity`); SCD versions chain with no gap or overlap; fact totals reconcile to the source | business rules a generic test cannot express |

- `dbt build` skips the models downstream of a failing test. So a broken key never reaches the marts the dashboard reads.
- Quantity-99 lines are **flagged, not deleted**: `is_quantity_suspect`. Reconciliation to the source still holds, and the dashboard shows both numbers.

## 7. Dashboard

Power BI Desktop report in `powerbi/`. It is saved as a Power BI project:
- the model is TMDL text and the report is PBIR JSON, so changes show up as normal Git diffs;
- it reads only the seven mart tables in `metroeats_dbt` (Import mode), never `metroeats_raw`;
- customer names, email and phone are not imported.

Model and measures:
- **Relationships.** Single-direction, from each dimension to both facts. `dim_item` relates to `fct_order_lines` only.
- **Clean vs as-reported.** `Delivered Gross (Clean)` is delivered lines with `is_quantity_suspect = false`. `Delivered Gross (As Reported)` keeps every delivered line.
- **Other measures.** Cancellation Rate, Avg Order Value (Clean), Avg Tip, Orders per Customer, Lost Gross (Cancelled, Clean), and clean vs reported branch rank (`RANKX`).
- **KPIs.** Each page has a row of aggregated KPI cards.
- **Filters.** Four slicers are synced across both pages: month, cuisine, loyalty tier at order time, and restaurant city. Page 2 adds a brand slicer.

**Page 1: Revenue you can trust**

![Page 1](docs/dashboard_revenue.png)

| View | Business question | Answer |
|---|---|---|
| Monthly line, clean vs as reported | Is revenue growing? | No. Clean revenue is flat at $6–7.5K a month; the Aug and Oct 2024 spikes are qty-99 lines |
| Top-10 table, reported vs clean rank | Which branches really lead? | Three of the reported top 10 rank 16th or lower on clean gross (Patty Palace #27, Bangkok Bites #2 #33). Sakura House #4, reported #7, is #1 on clean gross |

**Page 2: Where to act**

![Page 2](docs/dashboard_where_to_act.png)

| View | Business question | Answer |
|---|---|---|
| Cancellation rate by branch and by cuisine | Where do we lose orders? | 11.4% of orders are cancelled, worth $10,969 of clean gross. Vegan is highest at 15.3% |
| Tier table (tier at order time) | Does the loyalty tier change behaviour? | Hardly. Bronze, Silver and Gold have about the same orders per customer (12.8–13.1), order value ($36–38) and tip (~$3.10) |

Brand slicer set to Spice Route: same brand, but #3 cancels 19.7% of orders and #4 only 4.1%.

![Brand filter](docs/dashboard_brand_filter.png)

**Actions**
1. Block quantities above 20 at order entry and restate revenue on the clean basis.
2. Rank and reward branches on clean gross only.
3. Review high-cancel branches against their brand peers, starting with Spice Route #3.
4. Rethink tier perks: they do not change how customers order.

The screenshots come from Power BI Desktop with a Chinese UI, so empty slicers read 所有 ("All").

## 8. Assumptions and limitations

**Assumptions**
- **Revenue.** Revenue means `gross_amount` (line total) on delivered orders. Cancelled orders count only in cancellation measures.
- **Net amount.** `net_amount` is NULL when the discount is unknown. The dashboard uses gross for that reason.
- **Tier.** Tier means the tier at order time (the SCD Type 2 version), not today's tier.

**Limitations**
- **Quantity = 99.** 62 lines (55 of them delivered) are treated as entry errors. They are flagged, not corrected; the true quantity is unknown.
- **SCD dates.**
  - History starts when the snapshot first ran. Versions are dated by dbt run time, not by when the tier actually changed.
  - Customer 3's Silver → Gold change was simulated in `metroeats_raw` for the demo. A fresh load from the CSVs has no changed customers.
- **Signup dates.** 1,155 orders are dated before the customer's signup date. Signup date looks unreliable, so it is not used for cohorts.
- **Cities.** 87.5% of orders have a customer city different from the restaurant city, which looks synthetic. City filters describe where the restaurant is, not delivery zones.
- **Possible duplicates.** Restaurants 41/42 may duplicate 1/2. They have no orders, so they are flagged (`is_possible_duplicate`) and kept.
- **Short last month.** February 2025 has only 4 days of data, so its drop in the trend is not real.
- **Item filters.** `fct_orders` has no item key. Item filters would only affect line-level measures, so the report has no item slicer.
- **Import mode.** The report shows data as of its last refresh.

## 9. Setup

You need:
- Python 3.12 or later (tested with 3.14);
- the Google Cloud CLI;
- a GCP project with the BigQuery API on;
- for the dashboard, Power BI Desktop (Windows).

Commands below are PowerShell. On macOS or Linux use `source .venv/bin/activate` and `export METROEATS_GCP_PROJECT=...`.

```powershell
git clone https://github.com/zhuxingke6-cpu/metroeats-dbt.git
cd metroeats-dbt
python -m venv .venv
.venv\Scripts\activate
pip install -r requirements.txt

gcloud auth application-default login            # browser sign-in; dbt and the scripts use it
$env:METROEATS_GCP_PROJECT = "your-gcp-project-id"   # set in every new terminal

python scripts/load_raw.py     # creates metroeats_raw and loads the 5 CSVs
dbt debug                      # uses profiles.yml in this folder
dbt build                      # staging -> snapshot -> intermediate -> marts + 47 tests
dbt docs generate
dbt docs serve                 # lineage graph at http://localhost:8080
```

Expected result:
- `dbt build` finishes with `PASS=64`;
- three datasets exist: `metroeats_raw`, `metroeats_dbt` and `metroeats_snapshots`.

**Dashboard**
1. Open `powerbi/MetroEats.pbip` in Power BI Desktop.
2. Go to Home → Transform data → Edit parameters, and set `BigQueryProject` to your project id. The dataset stays `metroeats_dbt`.
3. Click Refresh. When asked, choose *Organizational account* → *Sign in* with the Google account that can read the project.

If you change the model or report in Desktop, save. The project files update and can be committed.
