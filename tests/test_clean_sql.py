"""Run the real loader and SQL files on the made-up sample, and check the answers.

Needs a running PostgreSQL server (PGHOST, PGPORT, PGUSER and PGPASSWORD, as in
load_data.py). The tests create their own temporary database and delete it at the
end, so they never touch dubai_property.
"""
import os
import sys
import uuid
from pathlib import Path

import psycopg
import pytest
from psycopg import sql

ROOT = Path(__file__).parent.parent
sys.path.insert(0, str(ROOT))
import load_data  # noqa: E402


def connect(dbname, **options):
    return psycopg.connect(
        host=os.environ.get("PGHOST", "localhost"), port=os.environ.get("PGPORT", "5432"),
        user=os.environ.get("PGUSER", "postgres"), password=os.environ.get("PGPASSWORD"),
        dbname=dbname, **options)


@pytest.fixture(scope="module")
def db():
    name = f"dubai_test_{uuid.uuid4().hex[:8]}"
    with connect("postgres", autocommit=True) as admin:
        admin.execute(sql.SQL("CREATE DATABASE {}").format(sql.Identifier(name)))
        try:
            with connect(name) as conn:
                conn.execute("CREATE SCHEMA raw")
                for table in load_data.REQUIRED:
                    load_data.load(conn, table, ROOT / "data" / "sample")
                for script in ("01_clean.sql", "03_answers.sql"):
                    conn.execute((ROOT / "sql" / script).read_text(encoding="utf-8"))
                yield conn
        finally:
            admin.execute(sql.SQL("DROP DATABASE {}").format(sql.Identifier(name)))


def rows(db, query):
    return db.execute(query).fetchall()


def test_only_normal_flat_sales_are_kept(db):
    # 31 New Tower + 40 Old Tower + 30 Garden House + 5 off-plan. The 8 bad rows and the
    # repeated row are gone.
    assert rows(db, "SELECT COUNT(*), COUNT(DISTINCT transaction_number) FROM sales") == [(106, 106)]


def test_only_single_flat_rents_are_kept(db):
    # 31 New Tower + 30 Garden House + 1 renewal. The 7 bad rows are gone.
    assert rows(db, "SELECT contract_type, COUNT(*) FROM rents GROUP BY 1 ORDER BY 1") == [
        ("New", 61), ("Renewed", 1)]


def test_rents_take_the_area_name_from_the_sales_file(db):
    assert rows(db, "SELECT DISTINCT official_area, area FROM rents ORDER BY 1") == [
        ("AL SAMPLE FIRST", "SAMPLE MARINA"), ("AL SAMPLE SECOND", "SAMPLE GARDENS")]


def test_dates_are_read_as_month_day_year(db):
    assert rows(db, "SELECT DISTINCT sale_date::text FROM sales") == [("2026-06-30",)]


def test_only_buildings_with_new_rents_are_comparable(db):
    # Old Tower has a renewal but no new contract, so it must not count.
    assert rows(db, "SELECT DISTINCT project, comparable FROM sales ORDER BY 1") == [
        ("GARDEN HOUSE", True), ("NEW TOWER", True), ("OLD TOWER", False)]


def test_yield_matches_the_answer_worked_out_by_hand(db):
    # Gardens: 48,000 / 60 = 800 rent per sqm, 600,000 / 60 = 10,000 price per sqm: 8.0%
    # Marina:  50,000 / 50 = 1,000 rent per sqm, 1,000,000 / 50 = 20,000 price per sqm: 5.0%
    assert rows(db, """SELECT area, ROUND(yield_percent::numeric, 1)::float
                       FROM area_yield ORDER BY yield_percent DESC""") == [
        ("SAMPLE GARDENS", 8.0), ("SAMPLE MARINA", 5.0)]


def test_mixing_old_and_new_buildings_would_give_the_wrong_winner(db):
    # Why the comparable column exists: with every ready sale, Marina's median price drops to
    # the old building's 8,000 per sqm. 1,000 / 8,000 = 12.5%, and Marina wrongly comes first.
    price = rows(db, """SELECT PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_per_sqm)
                        FROM sales WHERE area = 'SAMPLE MARINA' AND sale_type = 'Ready'""")[0][0]
    assert 100 * 1000 / price == 12.5
