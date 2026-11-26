-- Q5 财务异常评分
-- 除 R5 外每条规则都要求两个信号同时成立，命中计 1 分：
--   R1 利润与营收背离 / R2 收入质量 / R3 存货积压 / R4 现金流背离 / R5 毛利率下滑
-- 金融业整类排除，券商的应收是客户清算款，周转天数不可比。

WITH paired AS (
    SELECT a.stock_code,
           a.report_date,
           a.revenue_yoy, a.profit_yoy,
           a.ocf_ps,   b.ocf_ps  AS prev_ocf_ps,
           a.ar_days,  b.ar_days AS prev_ar_days,
           a.inv_days, b.inv_days AS prev_inv_days,
           a.gross_margin, b.gross_margin AS prev_gm
    FROM fact_financial a
    JOIN fact_financial b
      ON  a.stock_code = b.stock_code
     AND MONTH(a.report_date) = MONTH(b.report_date)
     AND DAY(a.report_date)   = DAY(b.report_date)
     AND YEAR(a.report_date)  = YEAR(b.report_date) + 1
),
scored AS (
    SELECT p.*,
           CASE WHEN profit_yoy - revenue_yoy > 50 AND revenue_yoy < 10
                THEN 1 ELSE 0 END AS r1,
           CASE WHEN revenue_yoy > 15 AND ar_days - prev_ar_days > 30
                THEN 1 ELSE 0 END AS r2,
           CASE WHEN inv_days - prev_inv_days > 30
                 AND revenue_yoy < 5
                 AND gross_margin < prev_gm - 2
                THEN 1 ELSE 0 END AS r3,
           CASE WHEN ocf_ps < 0 AND prev_ocf_ps > 0 AND profit_yoy > 0
                THEN 1 ELSE 0 END AS r4,
           CASE WHEN gross_margin < prev_gm - 5
                THEN 1 ELSE 0 END AS r5
    FROM paired p
    JOIN dim_stock    st ON st.stock_code = p.stock_code
    JOIN dim_industry i  ON i.industry_code = st.industry_code
    WHERE i.industry_level <> '金融'   -- 银行无非应收科目，非银有但口径不同，整类排除
),
flagged AS (
    SELECT *,
           r1 + r2 + r3 + r4 + r5 AS score,
           report_date > (SELECT MAX(report_date) FROM fact_financial) - INTERVAL 1 YEAR AS is_recent
    FROM scored
),
agg AS (
    SELECT stock_code,
           COUNT(*) FILTER (WHERE is_recent)      AS 近期观测期数,
           MAX(score) FILTER (WHERE is_recent)    AS 近期最高分,
           SUM(score) FILTER (WHERE is_recent)    AS 近期命中合计,
           MAX(score)                            AS 历史最高分,
           COUNT(*) FILTER (WHERE is_recent AND score >= 2) AS 多指标共振期数,
           string_agg(DISTINCT CASE WHEN r1 = 1 THEN 'R1' END, ',')
               FILTER (WHERE is_recent)              AS 命中R1,
           string_agg(DISTINCT CASE WHEN r2 = 1 THEN 'R2' END, ',')
               FILTER (WHERE is_recent)              AS 命中R2,
           string_agg(DISTINCT CASE WHEN r3 = 1 THEN 'R3' END, ',')
               FILTER (WHERE is_recent)              AS 命中R3,
           string_agg(DISTINCT CASE WHEN r4 = 1 THEN 'R4' END, ',')
               FILTER (WHERE is_recent)              AS 命中R4,
           string_agg(DISTINCT CASE WHEN r5 = 1 THEN 'R5' END, ',')
               FILTER (WHERE is_recent)              AS 命中R5,
           arg_max(report_date, score)           AS 最差报告期
    FROM flagged
    GROUP BY stock_code
)
SELECT st.stock_name                                   AS 股票,
       i.industry_name                                 AS 行业,
       a.近期观测期数,
       COALESCE(a.近期最高分, 0)                       AS 近期最高分,
       COALESCE(a.近期命中合计, 0)                     AS 近期命中合计,
       a.历史最高分,
       a.多指标共振期数,
       concat_ws(' ',
           a.命中R1, a.命中R2, a.命中R3, a.命中R4, a.命中R5) AS 命中规则,
       a.最差报告期,
       CASE WHEN COALESCE(a.近期最高分, 0) >= 3 THEN '高风险'
            WHEN COALESCE(a.近期最高分, 0) = 2  THEN '关注'
            WHEN COALESCE(a.近期最高分, 0) = 1  THEN '轻微'
            ELSE '正常' END                            AS 风险分级
FROM agg a
JOIN dim_stock    st ON st.stock_code = a.stock_code
JOIN dim_industry i  ON i.industry_code = st.industry_code
ORDER BY COALESCE(a.近期最高分, 0) DESC, COALESCE(a.近期命中合计, 0) DESC, st.stock_code;
