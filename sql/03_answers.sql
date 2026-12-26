-- 03_answers.sql
-- Worked answers to sql/02_questions.sql. Each one has:
--   WHAT: what the query does     SAY: how to explain it in an interview

-- Q1. How many flat sales are there, and what is the median price?
-- WHAT: counts every row, and finds the middle price.
-- SAY:  "I used the median because a few very expensive flats pull the average up."
SELECT COUNT(*)                                               AS sales,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_aed)::numeric)
                                                              AS median_price_aed,
       ROUND(AVG(price_aed))                                  AS average_price_aed
FROM   sales;

-- Q2. How many sales happened in each month?
-- WHAT: DATE_TRUNC turns every date into the 1st of its month, so GROUP BY can count them.
-- SAY:  "I grouped daily sales into months to see the trend."
SELECT DATE_TRUNC('month', sale_date)::date AS month,
       COUNT(*)                             AS sales
FROM   sales
GROUP  BY month
ORDER  BY month;

-- Q3. Which 10 areas had the most sales?
-- WHAT: one group per area, biggest first, keep 10.
-- SAY:  "ORDER BY sorts the groups and LIMIT keeps the top 10."
SELECT area,
       COUNT(*) AS sales
FROM   sales
GROUP  BY area
ORDER  BY sales DESC
LIMIT  10;

-- Q4. What percentage of sales were Off-Plan and what percentage were Ready?
-- WHAT: each group's count divided by the total count.
-- SAY:  "The small query in brackets gives the total, so I can turn counts into percentages."
SELECT sale_type,
       COUNT(*)                                                       AS sales,
       ROUND(100.0 * COUNT(*) / (SELECT COUNT(*) FROM sales), 1)      AS percent_of_sales
FROM   sales
GROUP  BY sale_type;

-- Q5. Median price per sqm of ready flats in each area (at least 30 comparable sales)
-- WHAT: WHERE picks the rows first. HAVING then drops small areas.
-- SAY:  "Price per square metre lets me compare small and large flats fairly."
SELECT area,
       COUNT(*) AS sales,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_per_sqm)::numeric) AS price_per_sqm
FROM   sales
WHERE  sale_type = 'Ready'
  AND  comparable
GROUP  BY area
HAVING COUNT(*) >= 30
ORDER  BY price_per_sqm DESC;

-- Q6. Median rent per sqm of new contracts in each area (at least 30 contracts)
-- WHAT: the same idea as Q5, on the rents table.
-- SAY:  "I used new contracts because renewals often stay below today's market rent."
SELECT area,
       COUNT(*) AS contracts,
       ROUND(PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rent_per_sqm)::numeric) AS rent_per_sqm
FROM   rents
WHERE  contract_type = 'New'
GROUP  BY area
HAVING COUNT(*) >= 30
ORDER  BY rent_per_sqm DESC;

-- Q7. THE MAIN QUESTION: gross rental yield in each area
-- WHAT: Q5 and Q6 become two named steps (CTEs). JOIN puts them side by side by area.
-- SAY:  "Yield is yearly rent divided by price. Both are per square metre."
WITH area_price AS (
    SELECT area,
           COUNT(*) AS sales,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_per_sqm) AS price_per_sqm
    FROM   sales
    WHERE  sale_type = 'Ready' AND comparable
    GROUP  BY area
    HAVING COUNT(*) >= 30
),
area_rent AS (
    SELECT area,
           COUNT(*) AS contracts,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rent_per_sqm) AS rent_per_sqm
    FROM   rents
    WHERE  contract_type = 'New'
    GROUP  BY area
    HAVING COUNT(*) >= 30
)
SELECT area, sales, contracts,
       ROUND(price_per_sqm::numeric)                        AS price_per_sqm,
       ROUND(rent_per_sqm::numeric)                         AS rent_per_sqm,
       ROUND((100 * rent_per_sqm / price_per_sqm)::numeric, 1) AS yield_percent
FROM   area_price
JOIN   area_rent USING (area)
ORDER  BY 100 * rent_per_sqm / price_per_sqm DESC;

-- Q8 needs Q7 again, and so do Q9 and Power BI, so Q7 is saved as a view.
-- A view is a saved query that you can use like a table.
CREATE OR REPLACE VIEW area_yield AS
WITH area_price AS (
    SELECT area,
           COUNT(*) AS sales,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_per_sqm) AS price_per_sqm
    FROM   sales
    WHERE  sale_type = 'Ready' AND comparable
    GROUP  BY area
    HAVING COUNT(*) >= 30
),
area_rent AS (
    SELECT area,
           COUNT(*) AS contracts,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rent_per_sqm) AS rent_per_sqm
    FROM   rents
    WHERE  contract_type = 'New'
    GROUP  BY area
    HAVING COUNT(*) >= 30
)
SELECT area, sales, contracts, price_per_sqm, rent_per_sqm,
       100 * rent_per_sqm / price_per_sqm AS yield_percent
FROM   area_price
JOIN   area_rent USING (area);

-- Q8. Rank the areas by yield
-- WHAT: RANK gives 1 to the highest yield, 2 to the next, and so on.
-- SAY:  "RANK is a window function: it adds a position without grouping the rows."
SELECT RANK() OVER (ORDER BY yield_percent DESC) AS position,
       area,
       ROUND(yield_percent::numeric, 1)          AS yield_percent
FROM   area_yield
ORDER  BY position;

-- Q9. Where does AED 1,000,000 buy a typical ready 1-bedroom, and at what yield?
-- WHAT: finds the median 1-bedroom price in each area, keeps those within budget, adds the yield.
-- SAY:  "The yield is for all flats in the area, not only 1-bedrooms, because the rents
--        file has almost no bedroom information."
WITH one_bed AS (
    SELECT area,
           COUNT(*) AS one_bed_sales,
           PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_aed) AS median_price
    FROM   sales
    WHERE  sale_type = 'Ready' AND comparable AND rooms = '1 B/R'
    GROUP  BY area
    HAVING COUNT(*) >= 30
)
SELECT area, one_bed_sales,
       ROUND(median_price::numeric)      AS median_1bed_price,
       ROUND(yield_percent::numeric, 1)  AS yield_percent
FROM   one_bed
JOIN   area_yield USING (area)
WHERE  median_price <= 1000000
ORDER  BY area_yield.yield_percent DESC;

-- Q10. How did sales change from one month to the next, in %?
-- WHAT: LAG brings last month's number onto this month's row, so I can compare them.
-- SAY:  "LAG looks at the previous row. The first month is empty because nothing comes before it."
WITH monthly AS (
    SELECT DATE_TRUNC('month', sale_date)::date AS month,
           COUNT(*) AS sales
    FROM   sales
    GROUP  BY month
)
SELECT month, sales,
       ROUND(100.0 * (sales - LAG(sales) OVER (ORDER BY month))
                   / LAG(sales) OVER (ORDER BY month), 1) AS change_percent
FROM   monthly
ORDER  BY month;

-- CHECK. Is the ranking only caused by flat size? Small flats usually cost and rent for
-- more per sqm. Here the yield is worked out again using only flats of 40 to 80 sqm.
WITH p AS (
    SELECT area, PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_per_sqm) AS price
    FROM   sales
    WHERE  sale_type = 'Ready' AND comparable AND size_sqm BETWEEN 40 AND 80
    GROUP  BY area HAVING COUNT(*) >= 30
),
r AS (
    SELECT area, PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY rent_per_sqm) AS rent
    FROM   rents
    WHERE  contract_type = 'New' AND size_sqm BETWEEN 40 AND 80
    GROUP  BY area HAVING COUNT(*) >= 30
)
SELECT area,
       ROUND(yield_percent::numeric, 1)        AS yield_all_sizes,
       ROUND((100 * rent / price)::numeric, 1) AS yield_40_to_80_sqm
FROM   p JOIN r USING (area) JOIN area_yield USING (area)
ORDER  BY yield_percent DESC;
