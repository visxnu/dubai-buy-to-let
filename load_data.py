"""Load the Dubai Land Department CSV files into PostgreSQL.

Usage:
    python load_data.py                 the real files, from data/raw
    python load_data.py data/sample     the small made-up files

It reads every transactions*.csv and rents*.csv file in the folder and
loads them, unchanged, into the tables raw.transactions and raw.rents.
Every column is stored as text. Cleaning happens later, in sql/01_clean.sql,
so the original data is never altered.

Connection: database dubai_property on this computer, user postgres.
You are asked for the password. To change any of these, set the standard
PGHOST, PGPORT, PGUSER, PGDATABASE or PGPASSWORD environment variables.
"""
import csv
import getpass
import os
import sys
from pathlib import Path

import psycopg
from psycopg import sql

RAW_DIR = Path(__file__).parent / "data" / "raw"

# Columns that sql/01_clean.sql needs. Loading stops if one is missing.
REQUIRED = {
    "transactions": {
        "transaction_number", "instance_date", "group_en", "procedure_en",
        "is_offplan_en", "area_en", "prop_type_en",
        "prop_sb_type_en", "trans_value", "procedure_area", "rooms_en", "project_en",
    },
    "rents": {
        "registration_date", "start_date", "end_date", "version_en",
        "area_en", "annual_amount", "actual_area", "prop_type_en",
        "prop_sub_type_en", "total_properties", "project_en",
    },
}


def read_header(path):
    with path.open(encoding="utf-8-sig", newline="") as f:
        return [name.strip().lower() for name in next(csv.reader(f), [])]


def load(conn, table, folder=RAW_DIR):
    files = sorted(folder.glob(f"{table}*.csv"))
    if not files:
        sys.exit(f"No {table}*.csv file found in {folder}")

    header = read_header(files[0])
    missing = REQUIRED[table] - set(header)
    if missing:
        sys.exit(f"{files[0].name} is missing these columns: {', '.join(sorted(missing))}")

    target = sql.Identifier("raw", table)
    columns = sql.SQL(", ").join(sql.Identifier(c) for c in header)
    conn.execute(sql.SQL("DROP TABLE IF EXISTS {} CASCADE").format(target))
    conn.execute(sql.SQL("CREATE TABLE {} ({})").format(
        target,
        sql.SQL(", ").join(sql.SQL("{} text").format(sql.Identifier(c)) for c in header),
    ))

    copy = sql.SQL("COPY {} ({}) FROM STDIN").format(target, columns)
    for path in files:
        if read_header(path) != header:
            sys.exit(f"{path.name} has different columns from {files[0].name}")
        rows = 0
        with path.open(encoding="utf-8-sig", newline="") as f, \
                conn.cursor() as cur, cur.copy(copy) as out:
            reader = csv.reader(f)
            next(reader)
            for line in reader:
                if not line:
                    continue
                if len(line) != len(header):
                    sys.exit(f"{path.name}, line {reader.line_num}: expected "
                             f"{len(header)} values, found {len(line)}")
                out.write_row([value.strip() or None for value in line])
                rows += 1
        print(f"  {path.name}: {rows:,} rows")


def main():
    folder = Path(sys.argv[1]) if len(sys.argv) > 1 else RAW_DIR
    password = os.environ.get("PGPASSWORD") or getpass.getpass("PostgreSQL password: ")
    with psycopg.connect(
        host=os.environ.get("PGHOST", "localhost"),
        port=os.environ.get("PGPORT", "5432"),
        user=os.environ.get("PGUSER", "postgres"),
        dbname=os.environ.get("PGDATABASE", "dubai_property"),
        password=password,
    ) as conn:
        conn.execute("CREATE SCHEMA IF NOT EXISTS raw")
        for table in REQUIRED:
            print(f"Loading {table}")
            load(conn, table, folder)
    print("Done. Next: run sql/01_clean.sql in pgAdmin.")


if __name__ == "__main__":
    main()
