"""Load the five MetroEats CSVs into BigQuery dataset metroeats_raw.

Every column is loaded as STRING on purpose: the raw layer keeps the export
exactly as delivered (ZIP '02108' keeps its leading zero, 'DELIVERED' keeps its
casing), and all casting/cleaning happens in the dbt staging models.

Usage: python scripts/load_raw.py [project_id]
       (default: the METROEATS_GCP_PROJECT environment variable)
"""
import csv
import os
import pathlib
import sys

from google.cloud import bigquery

PROJECT = sys.argv[1] if len(sys.argv) > 1 else os.environ.get("METROEATS_GCP_PROJECT")
if not PROJECT:
    sys.exit("Set METROEATS_GCP_PROJECT (or pass the project id as an argument).")
DATASET = "metroeats_raw"
DATA = pathlib.Path(__file__).resolve().parent.parent / "data"
TABLES = ["customers", "restaurants", "menu_items", "drivers", "orders"]

client = bigquery.Client(project=PROJECT)
ds = bigquery.Dataset(f"{PROJECT}.{DATASET}")
ds.location = "US"
client.create_dataset(ds, exists_ok=True)

for name in TABLES:
    path = DATA / f"{name}.csv"
    with open(path, newline="", encoding="utf-8") as f:
        header = next(csv.reader(f))
    job_config = bigquery.LoadJobConfig(
        source_format=bigquery.SourceFormat.CSV,
        skip_leading_rows=1,
        schema=[bigquery.SchemaField(col, "STRING") for col in header],
        write_disposition=bigquery.WriteDisposition.WRITE_TRUNCATE,
    )
    with open(path, "rb") as f:
        client.load_table_from_file(f, f"{PROJECT}.{DATASET}.{name}", job_config=job_config).result()
    rows = client.get_table(f"{PROJECT}.{DATASET}.{name}").num_rows
    print(f"{DATASET}.{name}: {rows} rows, {len(header)} columns")
