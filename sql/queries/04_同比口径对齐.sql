-- Q4 同报告期同比
-- 财务是累计口径，自关联按 MONTH/DAY 对齐、YEAR 差 1，才能做同期比较。

WITH latest AS (
    SELECT MAX(report_date) AS rd FROM fact_financial
),
paired AS (
    SELECT a.stock_code,
           a.report_date                AS cur_rd,
           b.report_date                AS prev_rd,
           a.revenue_yoy, a.profit_yoy,
           a.ar_days,      b.ar_days      AS prev_ar_days,
           a.inv_days,     b.inv_days     AS prev_inv_days,
           a.gross_margin, b.gross_margin AS prev_gross_margin
    FROM fact_financial a
    JOIN fact_financial b
      ON  a.stock_code   = b.stock_code
     AND MONTH(a.report_date) = MONTH(b.report_date)
     AND DAY(a.report_date)   = DAY(b.report_date)
     AND YEAR(a.report_date)  = YEAR(b.report_date) + 1
)
SELECT st.stock_name            AS 股票,
       i.industry_name          AS 行业,
       p.cur_rd                 AS 本期,
       p.prev_rd                AS 去年同期,
       ROUND(p.revenue_yoy, 2)  AS 营收同比_pct,
       ROUND(p.profit_yoy, 2)   AS 净利同比_pct,
       ROUND(p.ar_days, 1)      AS 应收天数,
       ROUND(p.ar_days - p.prev_ar_days, 1)  AS 应收天数变化,
       ROUND(p.inv_days, 1)     AS 存货天数,
       ROUND(p.inv_days - p.prev_inv_days, 1) AS 存货天数变化,
       ROUND(p.gross_margin, 2) AS 主营利润率,
       ROUND(p.gross_margin - p.prev_gross_margin, 2) AS 利润率变化
FROM paired p
JOIN latest  l ON p.cur_rd = l.rd
JOIN dim_stock    st USING (stock_code)
JOIN dim_industry i  USING (industry_code)
WHERE i.industry_level <> '金融'      -- 银行无此科目，非银的应收是客户清算款，口径不可比
ORDER BY 应收天数变化 DESC NULLS LAST, st.stock_code;
