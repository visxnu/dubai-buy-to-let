-- 02_questions.sql
-- YOUR FILE. Write one query under each question, then run it.
-- Tables:
--   sales: sale_date, area, project, sale_type, rooms, price_aed, size_sqm,
--          price_per_sqm, comparable
--   rents: registration_date, area, project, contract_type, annual_rent_aed, size_sqm, rent_per_sqm
--
-- We use the MEDIAN (middle value), not the average, because a few very
-- expensive flats pull the average up. In PostgreSQL the median of a column is:
--   PERCENTILE_CONT(0.5) WITHIN GROUP (ORDER BY price_aed)

-- ============================================================ WARM-UP

-- Q1. How many flat sales are there, and what is the median price?
-- Hint: SELECT COUNT(*), then the median formula above.


-- Q2. How many sales happened in each month?
-- Hint: GROUP BY DATE_TRUNC('month', sale_date)


-- Q3. Which 10 areas had the most sales?
-- Hint: GROUP BY, ORDER BY ... DESC, LIMIT


-- Q4. What percentage of sales were Off-Plan and what percentage were Ready?
-- Hint: 100.0 * COUNT(*) / (SELECT COUNT(*) FROM sales)


-- ============================================================ CORE

-- Q5. What is the median price per sqm of READY flats in each area?
--     Use only comparable sales, and only areas with at least 30 of them.
-- Hint: WHERE filters rows before grouping. HAVING filters groups after.
-- Hint: comparable is TRUE or FALSE, so you can write  AND comparable
-- Think: why ready flats only? (You can't rent out a flat that isn't built.)


-- Q6. What is the median rent per sqm for NEW contracts in each area?
--     Keep only areas with at least 30 contracts.
-- Think: why new contracts only? (Renewals often stay below today's market rent.)


-- Q7. THE MAIN QUESTION. What is the gross rental yield in each area?
--     yield % = 100 * median rent per sqm / median price per sqm
-- Hint: put Q5 in a CTE called area_price and Q6 in a CTE called area_rent:
--   WITH area_price AS ( ... ), area_rent AS ( ... )
--   SELECT ... FROM area_price JOIN area_rent USING (area) ...


-- ============================================================ ADVANCED

-- Q8. Rank the areas by yield. Best area = 1.
-- Hint: wrap Q7 in one more CTE, then RANK() OVER (ORDER BY ... DESC)


-- Q9. An investor has AED 1,000,000. In which areas is the median READY
--     '1 B/R' price within budget? Show the yield next to each area.
-- Hint: a third CTE for the median price where rooms = '1 B/R'


-- Q10. How did the number of sales change from one month to the next, in %?
-- Hint: put Q2 in a CTE, then LAG(sales) OVER (ORDER BY month)
