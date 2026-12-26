-- 01_clean.sql
-- Turns the raw text tables into two clean tables: sales and rents.
-- Run the whole file in pgAdmin. It is safe to run again.
--
-- We only keep FLATS, because comparing a flat's rent with a villa's price
-- would give a meaningless yield.

SET datestyle = 'ISO, MDY';   -- how to read dates written like 6/30/2026

DROP VIEW  IF EXISTS dim_area;
DROP VIEW  IF EXISTS cleaning_log;
DROP TABLE IF EXISTS sales;
DROP TABLE IF EXISTS rents;
DROP TABLE IF EXISTS area_lookup;

-- ---------------------------------------------------------------- SALES
CREATE TABLE sales AS
SELECT DISTINCT ON (transaction_number, trans_value, procedure_area)
                                                  -- a few sales appear twice, once per nearby metro
       transaction_number,
       instance_date::timestamp::date             AS sale_date,
       UPPER(TRIM(area_en))                       AS area,
       UPPER(REGEXP_REPLACE(TRIM(project_en), '\s+', ' ', 'g')) AS project,
       CASE WHEN is_offplan_en ILIKE 'off%'
            THEN 'Off-Plan' ELSE 'Ready' END      AS sale_type,
       COALESCE(rooms_en, 'Unknown')              AS rooms,
       trans_value::numeric                       AS price_aed,
       procedure_area::numeric                    AS size_sqm,
       trans_value::numeric
           / procedure_area::numeric              AS price_per_sqm
FROM   raw.transactions
WHERE  group_en ILIKE 'sale%'                     -- no mortgages, no gifts
  AND  procedure_en IN ('Sale', 'Delayed Sell', 'Sell - Pre registration',
                        'Sale On Payment Plan')   -- normal sales only
  AND  prop_type_en = 'Unit'
  AND  prop_sb_type_en = 'Flat'
  AND  procedure_area::numeric BETWEEN 15 AND 1000           -- square metres
  AND  trans_value::numeric / NULLIF(procedure_area::numeric, 0)
           BETWEEN 2000 AND 150000                -- removes typing mistakes
ORDER  BY transaction_number, trans_value, procedure_area;

-- ---------------------------------------------------------------- AREA NAMES
-- PROBLEM: the two files name the same place differently.
--   Sales file: JUMEIRAH VILLAGE CIRCLE     Rents file: Al Barsha South Fourth
-- Joining on those names would lose many of the most popular areas.
-- SOLUTION: both files also have the project (building) name. For each project
-- we take the area name used in the sales file and give it to the rents.
CREATE TABLE area_lookup AS
SELECT DISTINCT ON (project)
       project, area
FROM  (SELECT UPPER(REGEXP_REPLACE(TRIM(project_en), '\s+', ' ', 'g')) AS project,
              UPPER(TRIM(area_en))                                     AS area,
              COUNT(*)                                                 AS times_used
       FROM   raw.transactions
       WHERE  project_en IS NOT NULL
         AND  prop_type_en = 'Unit'
       GROUP  BY 1, 2) AS names
ORDER  BY project, times_used DESC, area;

-- ---------------------------------------------------------------- RENTS
CREATE TABLE rents AS
SELECT r.registration_date::timestamp::date       AS registration_date,
       r.start_date::timestamp::date              AS start_date,
       r.end_date::timestamp::date                AS end_date,
       l.area                                     AS area,            -- the sales file's name
       UPPER(TRIM(r.area_en))                     AS official_area,   -- the rents file's name
       l.project                                  AS project,
       CASE WHEN r.version_en ILIKE 'new%'
            THEN 'New' ELSE 'Renewed' END         AS contract_type,
       r.annual_amount::numeric                   AS annual_rent_aed,
       r.actual_area::numeric                     AS size_sqm,
       r.annual_amount::numeric
           / r.actual_area::numeric               AS rent_per_sqm
FROM   (SELECT DISTINCT * FROM raw.rents) AS r     -- there is no contract number, so we
                                                  -- only remove rows identical in every column
JOIN   area_lookup AS l                           -- rents with no matching project are left out
  ON   l.project = UPPER(REGEXP_REPLACE(TRIM(r.project_en), '\s+', ' ', 'g'))
WHERE  r.prop_type_en = 'Unit'
  AND  r.prop_sub_type_en = 'Flat'                -- homes only: no offices, no labour camps
  AND  r.total_properties::numeric = 1            -- one contract, one flat
  AND  r.actual_area::numeric BETWEEN 15 AND 1000
  AND  r.annual_amount::numeric / NULLIF(r.actual_area::numeric, 0)
           BETWEEN 100 AND 10000;

-- ---------------------------------------------------------------- FAIR COMPARISON
-- PROBLEM: in some areas the rents come from new luxury buildings and the sales
-- come from old ones. Dividing one by the other gives a false yield: Jumeirah
-- Beach Residence showed 11.7%, but it is about 4.5% when the buildings match.
-- SOLUTION: mark each sale as comparable = TRUE when its project also has new
-- rent contracts. The yield uses only those sales.
ALTER TABLE sales ADD COLUMN comparable boolean NOT NULL DEFAULT FALSE;

UPDATE sales
SET    comparable = TRUE
WHERE  project IN (SELECT project FROM rents WHERE contract_type = 'New');

-- ---------------------------------------------------------------- HELPERS
-- One row per area. Power BI uses it to connect sales and rents.
CREATE VIEW dim_area AS
SELECT area FROM sales
UNION
SELECT area FROM rents;

-- What happened to the rows? You will quote this in interviews.
CREATE VIEW cleaning_log AS
SELECT 1 AS step, 'Sales file: all rows' AS description, COUNT(*) AS row_count FROM raw.transactions
UNION ALL
SELECT 2, 'Sales kept: normal flat sales', COUNT(*) FROM sales
UNION ALL
SELECT 3, 'Rents file: all rows', COUNT(*) FROM raw.rents
UNION ALL
SELECT 4, 'Rents that are single flats', COUNT(*)
FROM   (SELECT DISTINCT * FROM raw.rents) AS r
WHERE  prop_type_en = 'Unit' AND prop_sub_type_en = 'Flat' AND total_properties::numeric = 1
UNION ALL
SELECT 5, 'Rents kept: matched to a sales area by project', COUNT(*) FROM rents;

SELECT * FROM cleaning_log ORDER BY step;
