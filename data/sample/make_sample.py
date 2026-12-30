"""Write the two small sample files in this folder.

Usage:
    python data/sample/make_sample.py

Every row is MADE UP. The areas, buildings, prices and rents are not real, so
never quote these results. The numbers are round so that the right answer can be
worked out by hand (see tests/test_clean_sql.py).
"""
import csv
from pathlib import Path

HERE = Path(__file__).parent

SALE = {
    "transaction_number": "", "instance_date": "6/30/2026", "group_en": "Sales",
    "procedure_en": "Sale", "is_offplan_en": "Ready", "area_en": "Sample Marina",
    "prop_type_en": "Unit", "prop_sb_type_en": "Flat", "trans_value": "1000000",
    "procedure_area": "50", "rooms_en": "1 B/R", "project_en": "New Tower",
}
RENT = {
    "registration_date": "10/15/2026", "start_date": "11/1/2026", "end_date": "10/31/2027",
    "version_en": "New", "area_en": "Al Sample First", "annual_amount": "50000",
    "actual_area": "50", "prop_type_en": "Unit", "prop_sub_type_en": "Flat",
    "total_properties": "1", "project_en": "New Tower",
}


def sales():
    # Sample Marina: 31 sales in a new building at AED 20,000 per sqm...
    good = [dict(SALE) for _ in range(31)]
    # ...and 40 in an old building at AED 8,000 per sqm, where nobody signed a new rent.
    good += [dict(SALE, project_en="Old Tower", trans_value="800000", procedure_area="100")
             for _ in range(40)]
    # Sample Gardens: 30 sales at AED 10,000 per sqm.
    good += [dict(SALE, area_en="Sample Gardens", project_en="Garden House",
                  trans_value="600000", procedure_area="60") for _ in range(30)]
    good += [dict(SALE, is_offplan_en="Off-Plan", procedure_en="Sell - Pre registration")
             for _ in range(5)]
    bad = [
        dict(SALE, group_en="Mortgage", procedure_en="Mortgage Registration"),
        dict(SALE, group_en="Gifts", procedure_en="Grant"),
        dict(SALE, procedure_en="Lease to Own Registration"),    # not a normal sale
        dict(SALE, prop_type_en="Villa", prop_sb_type_en="Villa"),
        dict(SALE, prop_sb_type_en="Office"),
        dict(SALE, trans_value="1000"),                          # AED 20 per sqm: a typing mistake
        dict(SALE, trans_value="90000000"),                      # AED 1.8 million per sqm
        dict(SALE, procedure_area="0"),
    ]
    rows = good + bad
    for number, row in enumerate(rows, start=1):
        row["transaction_number"] = f"S-{number:03}"
    rows.append(dict(rows[0]))                                   # listed twice in the file
    return rows


def rents():
    def new(count, **values):
        # Different start dates, because rows identical in every column count as duplicates.
        return [dict(RENT, start_date=f"{9 + n // 28}/{n % 28 + 1}/2026", **values)
                for n in range(count)]

    good = new(31)
    # The same building, written with other capitals and an extra space.
    good += new(30, area_en="Al Sample Second", project_en="GARDEN  HOUSE",
                annual_amount="48000", actual_area="60")
    good += [dict(RENT, version_en="Renewed", project_en="Old Tower", annual_amount="70000",
                  actual_area="100")]
    bad = [
        dict(good[0]),                                           # identical in every column
        dict(RENT, prop_type_en="Villa", prop_sub_type_en="Villa"),
        dict(RENT, prop_sub_type_en="Office"),
        dict(RENT, total_properties="12"),                       # one contract for 12 flats
        dict(RENT, project_en="Unknown Building"),               # not in the sales file
        dict(RENT, annual_amount="500"),                         # AED 10 per sqm
        dict(RENT, actual_area="0"),
    ]
    return good + bad


def write(name, rows):
    with (HERE / name).open("w", encoding="utf-8", newline="") as f:
        out = csv.DictWriter(f, fieldnames=rows[0].keys(), lineterminator="\n")
        out.writeheader()
        out.writerows(rows)
    print(f"{name}: {len(rows)} rows")


if __name__ == "__main__":
    write("transactions_sample.csv", sales())
    write("rents_sample.csv", rents())
