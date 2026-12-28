# E-commerce Growth Diagnostics

> **TL;DR**
> - **Problem:** Weekly purchasing users are flat at about 90–108K outside a mid-November sale. Where are we losing them, and what should we fix first?
> - **Funnel:** 95% of product views never reach the cart. Once in the cart, 45% are bought, so the leverage is on the product page, not checkout.
> - **Retention:** the sale doubled weekly buyers (202K), but 179K churned the next week, and first-time buyers on its peak day (Nov 17) returned at half the usual rate: 9.7% within 13 days, against 20.8% before the sale.
> - **Data quality:** the cart event was under-logged until Nov 7 and purchases are missing for about 38 hours in mid-November, so the funnel uses only 19 clean days.
> - **Recommendation:** get one-time buyers to a second purchase, tested with the experiment proposed in §7.

## Interactive dashboard

[![Dashboard preview](docs/dashboard.png)](docs/index.html)

Download [`docs/index.html`](docs/index.html) and open it in a browser (it needs an internet connection for the chart library). It covers the funnel, retention, the sale-day finding, a what-if calculator and the experiment sizing.

---

## 1. Context & question

A multi-category online store wants to grow **weekly purchasing users** (WPU). As the product analyst, I was asked:

1. Where in the browse → cart → purchase journey do we lose the most users?
2. Do new users come back, and does buying make them stickier?
3. Is growth coming from new buyers, or are we leaking existing ones?
4. Which customer segments drive revenue, and which are at risk?
5. What should we change, and how would we test it?

**Data:** [eCommerce behavior data from multi category store](https://www.kaggle.com/datasets/mkechinov/ecommerce-behavior-data-from-multi-category-store) (REES46), event-level logs of `view`, `cart` and `purchase` events with user, session, product, category, brand and price.

## 2. Metric framework

| Level | Metric | Definition |
|---|---|---|
| North Star | Weekly purchasing users (WPU) | Distinct users with ≥1 purchase in the week |
| Input | Weekly active users | Distinct users with any event |
| Input | View → cart rate | Share of viewed product-sessions that are added to cart |
| Input | Cart → purchase rate | Share of carted product-sessions that are purchased |
| Input | Buyer retention | Share of a first-purchase cohort that buys again in week N |
| Guardrail | Average order value | Revenue ÷ purchase sessions |

WPU is the North Star rather than revenue because it counts customers getting value, and is not swung by a few high-priced orders; revenue quality is covered by the average-order-value guardrail.

## 3. Funnel — where do we lose users?

`sql/02_funnel.sql` · grain: one product within one session · clean days only (Nov 8–13, Nov 18–30)

![Funnel by category](outputs/figures/funnel_by_category.png)

- View → cart is the biggest leak (4.5%); cart → purchase is 45%, and 2.0% of product views end in a purchase.
- Electronics converts best (3.2%). Uncategorised products are 35% of views but convert at 1.5%, mostly because only 37% of their carts are bought.
- Items under $25 convert at 1.5%, against 2.4% for $100–300. Price and category are confounded, so this is a hypothesis to test.

## 4. Retention — do buyers come back?

`sql/03_cohort_retention.sql`

![Buyer retention by cohort](outputs/figures/retention_buyers.png)

- Cohorts from Oct 21 to Nov 4 repeat at 11–15% in week 1, then at roughly 6–12% in each later full week.
- The sale-week cohort (146K new buyers) repeats at 7.2%, about 35–40% below the late-October cohorts.

**Why the sale cohort returns less** · `sql/06_sale_buyers.sql`, `sql/07_repeat_by_first_day.sql`

![Repeat rate by first-purchase date](outputs/figures/repeat_by_first_day.png)

- The drop comes from one day. Nov 17 brought 79K first-time buyers, and 9.7% bought again within 13 days, against 20.8% before the sale. The rest of the sale week looks normal (22.4%).
- Product mix is ruled out: category and price differences explain about 0.04 of the 4.4-point gap.
- A slow week is ruled out as the main cause: people who first bought on Nov 18–23 returned within 7 days at 16.7%, against 15.8% before the sale.
- Still open: deal-seeking or purchases pulled forward. The data has no discount or channel information, so this needs a holdout at the next sale.

## 5. Growth accounting — new vs. retained vs. churned

`sql/04_growth_accounting.sql`

![Growth accounting](outputs/figures/growth_accounting.png)

- The sale week brought 202K buyers, 146K of them new. The next week 179K churned (quick ratio 0.43) and the base returned to about 100K.
- About 80% of a week's buyers don't buy the following week, so 30- or 60-day repeat purchase fits this store better than weekly churn.

## 6. Segments — who drives revenue?

`sql/05_rfm.sql`

![RFM segments](outputs/figures/rfm_segments.png)

- Champions are 10% of buyers and 36% of revenue.
- At-risk repeat buyers are 11% of buyers and 17% of revenue, and last bought about 6 weeks ago on average.
- 63% of buyers purchased in only one session.

## 7. Recommendation & experiment design

**Recommendation:** move recent one-time buyers (34% of all buyers) to a second purchase.

- **Hypothesis:** if we show personalised recommendations within 7 days of a first purchase, more buyers will purchase again, because the follow-up arrives while intent is still fresh.
- **Primary metric:** 30-day repeat purchase rate
- **Guardrails:** unsubscribe rate, average order value
- **Unit & split:** user-level, 50/50
- **Sample size (illustrative):** about 36K buyers per arm to detect +1 percentage point from an *assumed* 35% baseline (α = 0.05, power = 0.8). The real baseline must be measured first.
- **Duration:** about 2 weeks of enrolment at the ~58K new buyers seen in a normal week, plus a 30-day follow-up

## 8. Limitations

- Only a few months of data, so long-term retention and seasonality aren't visible.
- The first and last weeks are partial; they are flagged in the outputs and excluded from trend conclusions.
- No marketing, device or acquisition-channel data, so drop-offs can be located but not fully explained.
- The cart event was under-logged until Nov 7: 42–69% of purchase sessions had no cart event on those days, against about 1% on normal days afterwards. Cart metrics from before Nov 8 are not used.
- Purchase events are missing from Nov 14 18:09 to Nov 16 08:32, during the sale.
- 32% of events have no category; they are kept as `unknown`.
- Buyers' history before Oct 1 is not visible, so early-October "new" buyers include existing customers.

---

## How to run

```bash
python3 -m venv .venv
.venv/bin/pip install -r requirements.txt

# 1. Quick test on synthetic data (no download needed)
.venv/bin/python scripts/make_sample_data.py
.venv/bin/python scripts/run_sql.py --source sample

# 2. Real data: download the monthly CSVs (see data/README.md) into data/raw/, then
.venv/bin/python scripts/run_sql.py --source raw                         # every CSV in data/raw/
.venv/bin/python scripts/run_sql.py --source raw --files 2019-Oct.csv    # one month
```

**In Google Colab:** put this folder in Google Drive as `MyDrive/ecommerce-growth-diagnostics` (or push it to GitHub),
open `notebooks/01_analysis.ipynb` in Colab, add a `KAGGLE_API_TOKEN` secret, and run the first code cell. It downloads
the data through the Kaggle API and runs the SQL; see the notebook's "Running in Google Colab" section.

Each query in `sql/` writes its result to `outputs/<query>.csv`. The analysis, charts and findings are in
[`notebooks/01_analysis.ipynb`](notebooks/01_analysis.ipynb), which reads only those CSVs (open it in VS Code or
JupyterLab with the `.venv` kernel); its charts are also saved to `outputs/figures/`.

## Repo structure

```
sql/                 one file per analysis step (DuckDB SQL)
scripts/run_sql.py   loads the events and runs every query in order
scripts/make_sample_data.py   small synthetic dataset for testing
data/raw/            downloaded CSVs (git-ignored)
outputs/             query results (CSV) and charts
notebooks/           charts and narrative
dashboard/page.html  dashboard layout, text and chart code
scripts/build_dashboard.py   embeds outputs/*.csv and writes docs/index.html
docs/index.html      the finished dashboard, one file with its data
```
