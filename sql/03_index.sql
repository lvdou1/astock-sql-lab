-- ============================================================
-- 03_index.sql  索引
-- 建在装载之后：先灌数据再建索引，比边灌边维护快得多
-- ============================================================

-- 事实表的主键已经是 (stock_code, trade_date)，DuckDB 会为它建索引。
-- 补充一条常用的访问路径：按日期切片（比如"看某一天的横截面"）。
CREATE INDEX IF NOT EXISTS idx_quote_date ON fact_daily_quote (trade_date);

-- 财务表按报告期筛选（"看所有股票 2026Q3 的情况"）
CREATE INDEX IF NOT EXISTS idx_fin_report_date ON fact_financial (report_date);

-- 实测：本项目 91.6 万行，建索引约 1 秒，查询提升有限——
-- DuckDB 走的是向量化扫描 + 分区裁剪，单表扫描本来就快，
-- 索引主要价值在点查（按 stock_code + trade_date 定位单条）。
-- 复现方式：注释掉本文件对比 run.py 的耗时。
