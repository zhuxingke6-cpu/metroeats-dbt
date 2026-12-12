"""Run a .sql file (or inline SQL) on BigQuery and print the result as a table.

Usage: python scripts/run_sql.py <file.sql | "SELECT ..."> [--csv out.csv]
The token {project} in the SQL is replaced with METROEATS_GCP_PROJECT.
Multiple statements separated by ';' are run as one BigQuery script; the last
statement's result is printed.
"""
import os
import pathlib
import sys

from google.cloud import bigquery

PROJECT = os.environ.get("METROEATS_GCP_PROJECT")
if not PROJECT:
    sys.exit("Set METROEATS_GCP_PROJECT to your GCP project id first.")

arg = sys.argv[1]
p = pathlib.Path(arg)
sql = p.read_text(encoding="utf-8-sig") if p.suffix == ".sql" and p.exists() else arg
sql = sql.replace("{project}", PROJECT)
client = bigquery.Client(project=PROJECT)
job = client.query(sql)
rows = list(job.result())
if not rows:
    print(f"OK ({job.num_dml_affected_rows or 0} rows affected)")
    sys.exit()
cols = list(rows[0].keys())
data = [["" if r[c] is None else str(r[c]) for c in cols] for r in rows]
w = [max(len(c), *(len(d[i]) for d in data)) for i, c in enumerate(cols)]
print("  ".join(c.ljust(w[i]) for i, c in enumerate(cols)))
print("  ".join("-" * w[i] for i in range(len(cols))))
for d in data:
    print("  ".join(v.ljust(w[i]) for i, v in enumerate(d)))
print(f"({len(rows)} rows)")
if "--csv" in sys.argv:
    import csv
    out = sys.argv[sys.argv.index("--csv") + 1]
    with open(out, "w", newline="", encoding="utf-8") as f:
        csv.writer(f).writerows([cols] + data)
