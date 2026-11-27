-- Q1 区间收益与年化
-- 取区间首尾收盘价算累计收益，按实际交易日数折年化；只统计首尾两端都在区间内的标的。
-- 注意：这 730 只里仍有 106 只中途有停牌缺口，首尾取价不受影响，但年化会略微偏高。

WITH span AS (
    SELECT stock_code,
           MIN(trade_date) AS d0,
           MAX(trade_date) AS d1,
           COUNT(*)        AS n_days      -- 实际交易日数，用于年化折算
    FROM fact_daily_quote
    GROUP BY stock_code
    -- 统一评估窗口：只保留区间内全程有数据的标的。
    -- 2022 年后上市的新股窗口更短，累计收益不可与全程标的直接比较
    -- （例如德明利 2022-07 上市，五年涨幅会被高估）。详见 Q6 的交易日覆盖检查。
    -- 首尾两端都要落在全市场区间内：只查起始日的话，中途退市/长期停牌的标的会混进来
    HAVING MIN(trade_date) = (SELECT MIN(trade_date) FROM fact_daily_quote)
       AND MAX(trade_date) = (SELECT MAX(trade_date) FROM fact_daily_quote)
),
px AS (
    SELECT s.stock_code, s.d0, s.d1, s.n_days,
           MAX(CASE WHEN q.trade_date = s.d0 THEN q.close END) AS p0,
           MAX(CASE WHEN q.trade_date = s.d1 THEN q.close END) AS p1
    FROM span s
    JOIN fact_daily_quote q USING (stock_code)
    GROUP BY s.stock_code, s.d0, s.d1, s.n_days
)
SELECT st.stock_name                                      AS 股票,
       st.board                                           AS 板块,
       st.index_membership                                AS 所属指数,
       i.industry_name                                    AS 行业,
       px.d0                                              AS 起始日,
       px.d1                                              AS 结束日,
       ROUND(px.p0, 2)                                    AS 期初价,
       ROUND(px.p1, 2)                                    AS 期末价,
       ROUND((px.p1 / px.p0 - 1) * 100, 2)                AS 累计收益_pct,
       ROUND((POWER(px.p1 / px.p0, 252.0 / (px.n_days - 1)) - 1) * 100, 2) AS 年化_pct
FROM px
JOIN dim_stock   st USING (stock_code)
JOIN dim_industry i USING (industry_code)
ORDER BY 累计收益_pct DESC, stock_code;
