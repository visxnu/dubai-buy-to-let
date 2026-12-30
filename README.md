# Dubai Buy-to-Let: where does an investor get the best rent for the price?

**Answer:** Dubai Production City, at 9.3% gross yield, against 6.4% for the median of 62 areas. A typical ready 1-bedroom there costs about AED 650,000.

**[Open the live dashboard](https://visxnu.github.io/dubai-buy-to-let/dashboard/)**

![Dashboard: areas ranked by gross yield, and price against yield](dashboard/dashboard.png)

## Key findings
- **Cheaper areas usually give higher yields.** Areas around AED 8,000 to 11,000 per sqm lead the ranking. Palm Jumeirah, at about AED 31,400 per sqm, yields 4.6%.
- **AED 1,000,000 is enough for a typical 1-bedroom in 21 areas**, with yields from 6.7% to 9.3%.
- **Three in four flat sales (74.7%) are off-plan**, so they can't earn rent yet.

Full results: [`docs/findings.md`](docs/findings.md)

## Business question
A small investor wants to buy one flat in Dubai and rent it out. Which areas give the highest gross rental yield, and which fit a budget of AED 1,000,000?

## Data
Official open data from the [Dubai Land Department](https://dubailand.gov.ae/en/open-data/real-estate-data/): sales transactions (January to November 2026) and rent contracts in freehold areas (September to November 2026). The CSV files are not stored here because of their size.

## Method
1. Load both files into PostgreSQL without changing them (`load_data.py`).
2. Clean them: flats only, normal sales only, no duplicates or impossible prices (`sql/01_clean.sql`).
3. Match the area names. The two files call the same place by different names (Jumeirah Village Circle is Al Barsha South Fourth in the rents file), so rents are matched to sales areas through the project name.
4. Compare the same buildings. Only sales in projects that also have new rent contracts count towards the yield, because mixing old buildings' prices with new buildings' rents gave false results.
5. Compare median rent per sqm (new contracts) with median price per sqm (ready flats) in each area (`sql/03_answers.sql`).
6. Repeat the calculation for flats of 40 to 80 sqm only, to check that flat size does not explain the ranking.
7. Show the results in a dashboard (`dashboard/`).

## Limits
- The rents file has no rows for the last day of each month.
- This is **gross** yield. Service charges, empty months and fees are not included.
- The area medians compare different flats. If rented flats are smaller than sold flats in an area, its yield looks higher than it is.
- Rent contracts without a project name that also appears in the sales file are left out.
- Areas with fewer than 30 sales or 30 new contracts are left out.

## How to run
1. Download the files into `data/raw/`, with names starting `transactions` and `rents`.
2. Create a PostgreSQL database called `dubai_property`.
3. `pip install -r requirements.txt`, then `python load_data.py`.
4. Run `sql/01_clean.sql`, then `sql/03_answers.sql`. The questions alone are in `sql/02_questions.sql`.

### Try it without the big files
`data/sample/` has two small files with **made-up** areas, buildings and prices. Load them into a separate database, because loading replaces the raw tables:

1. Create a database called `dubai_sample`, and set the `PGDATABASE` environment variable to that name.
2. `python load_data.py data/sample`, then run `sql/01_clean.sql` and `sql/03_answers.sql` in it.

Sample Gardens should come first at 8.0%, and Sample Marina second at 5.0%.

## Tests
`pip install -r requirements-dev.txt`, then `python -m pytest`. The 7 tests run the real SQL files on the sample in a temporary PostgreSQL database, and GitHub runs them on every push. They check that:
- mortgages, villas, offices, typing mistakes and repeated rows are removed
- rents get the right area when the two files use different names
- the yield matches an answer worked out by hand
- mixing old and new buildings would put the wrong area first (12.5% instead of 5.0%), which is the mistake step 4 prevents

## Who did what
I downloaded the data, set up the PostgreSQL database, and ran the loading and cleaning scripts. The scripts, SQL answers, dashboard, tests and written findings were prepared with an AI assistant (Claude).

This is a portfolio project, not investment advice.
