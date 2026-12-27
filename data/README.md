# Data

Source: **eCommerce behavior data from multi category store** (REES46), on Kaggle:
https://www.kaggle.com/datasets/mkechinov/ecommerce-behavior-data-from-multi-category-store

1. Sign in to Kaggle and download the dataset (monthly files such as `2019-Oct.csv` and `2019-Nov.csv`; each is several GB).
2. Unzip the CSVs into `data/raw/`. Any file matching `data/raw/*.csv` is loaded.
3. Run `.venv/bin/python scripts/run_sql.py --source raw`.

Start with one month if your laptop is short on memory or disk; add the second month once the queries work.

Columns: `event_time` (UTC), `event_type` (`view` / `cart` / `purchase` / `remove_from_cart`), `product_id`, `category_id`, `category_code`, `brand`, `price`, `user_id`, `user_session`.

`data/raw/` and the DuckDB database file are git-ignored; don't commit them.
