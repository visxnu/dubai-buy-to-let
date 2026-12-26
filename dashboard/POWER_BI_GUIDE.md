# Build the Power BI version

## 1. Connect
1. Home > Get data > PostgreSQL database. Server `localhost`, database `dubai_property`, mode **Import**.
2. Sign in on the **Database** tab with user `postgres` and your password.
3. Tick `public.sales`, `public.rents`, `public.dim_area` and `public.area_yield`, then Load.

## 2. Connect the tables (Model view)
- Drag `dim_area[area]` to `sales[area]`, and `dim_area[area]` to `rents[area]`. Both are one-to-many, single direction.
- Drag `dim_area[area]` to `area_yield[area]` (one-to-one).

## 3. Add these measures (Modeling > New measure, one at a time)
```dax
Flat Sales = COUNTROWS(sales)
```
```dax
Median Price = MEDIAN(sales[price_aed])
```
```dax
Off-Plan % = DIVIDE(CALCULATE([Flat Sales], sales[sale_type] = "Off-Plan"), [Flat Sales])
```
```dax
Price per sqm = CALCULATE(MEDIAN(sales[price_per_sqm]), sales[sale_type] = "Ready", sales[comparable] = TRUE())
```
```dax
Rent per sqm = CALCULATE(MEDIAN(rents[rent_per_sqm]), rents[contract_type] = "New")
```
```dax
Gross Yield =
VAR SalesUsed = CALCULATE(COUNTROWS(sales), sales[sale_type] = "Ready", sales[comparable] = TRUE())
VAR RentsUsed = CALCULATE(COUNTROWS(rents), rents[contract_type] = "New")
RETURN IF(SalesUsed >= 30 && RentsUsed >= 30, DIVIDE([Rent per sqm], [Price per sqm]))
```
Format **Off-Plan %** and **Gross Yield** as percentages with 1 decimal.

## 4. Build three pages
| Page | Visuals |
|---|---|
| Market overview | Cards: Flat Sales, Median Price, Off-Plan %. Stacked column chart: `sales[sale_date]` by month, Flat Sales, legend `sales[sale_type]` |
| Where to buy | Bar chart: `dim_area[area]` by Gross Yield, Top N filter = 12. Scatter chart: Values `dim_area[area]`, X Price per sqm, Y Gross Yield |
| Area detail | Slicer: `dim_area[area]`. Cards: Gross Yield, Price per sqm, Rent per sqm, Flat Sales |

## 5. Check your numbers
With no filter: Flat Sales 109,705 · Median Price about 1,230,443 · Off-Plan % 74.7%.
With Jumeirah Village Circle selected: Gross Yield 7.3% · Price per sqm 13,932 · Rent per sqm 1,015.
If yours match, save the file as `dubai-buy-to-let.pbix` in this folder.
