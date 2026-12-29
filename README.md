# Driving Repeat Purchases

*E-commerce growth diagnostics on 110M shopping events*

> **TL;DR**
> - **Problem:** Weekly purchasing users are flat at about 90–108K outside a mid-November sale. Only 35% of first-time buyers purchase again within 30 days; after a second purchase, 56% make a third.
> - **Why it matters:** buyers with two purchases bring in $762 each, against $348 for one. Repeat buyers are 30% of buyers and 66% of GMV.
> - **Funnel:** 95% of product views never reach the cart. Once in the cart, 45% are bought, so the leverage is on the product page, not checkout.
> - **Sale:** it doubled weekly buyers (202K), but 179K of them did not buy the next week, and first-time buyers on its peak day (Nov 17) returned at half the usual rate: 9.7% within 13 days, against 20.8% before the sale.
> - **Data quality:** the cart event was under-logged until Nov 7 and purchases are missing for about 50 hours in mid-November, so the funnel uses only 19 clean days.
> - **Recommendation:** push for the second purchase. Test a 7-day coupon after a first purchase (§7).

## Interactive dashboard

[![Dashboard preview](docs/dashboard.png)](docs/index.html)

Download [`docs/index.html`](docs/index.html) and open it in a browser (it needs an internet connection for the chart library). It follows one story: the first purchase, the second purchase, the sale, who to push, and the test. It also has a what-if calculator, a coupon break-even calculator and the experiment sizing.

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

**The second purchase is the hardest step** · `sql/13_next_purchase_curve.sql`, `sql/14_gmv_by_purchase_count.sql`

![Chance of another purchase and GMV per buyer](outputs/figures/second_purchase.png)

- 35% of buyers purchase again within 30 days of their first purchase, 56% after the second and 72% after the third.
- GMV per buyer rises from $348 with one purchase to $762 with two and $1,274 with three, and each purchase is larger too.
- This is a reason to test, not proof: frequent buyers already spent more on their first purchase ($394 at two purchases, $785 at ten or more).

**Why the sale cohort returns less** · `sql/06`, `07`, `10`, `11` and `12`

![Repeat rate by first-purchase date](outputs/figures/repeat_by_first_day.png)

- Nov 17 brought 79K first-time buyers, and 9.7% bought again within 13 days, against 20.8% before the sale.
- The pattern belongs to the whole sale, not one day. Nov 16 looks normal only because many of its buyers bought again on Nov 17. Leaving out the next day for everyone, 10.1% of Nov 16 buyers returned, against 17.1% of ordinary buyers.
- Product mix is ruled out: category and price differences explain about 0.04 of the 4.4-point gap.
- A slow week is ruled out as the main cause: people who first bought on Nov 18–23 returned within 7 days at 16.7%, against 15.8% before the sale.
- Late logging is ruled out: 96–97% of Nov 16–17 purchases follow a view of the product in the previous 24 hours, against 99.7% on an ordinary day.
- Impulse buying is not supported as the main cause: 12.2% of Nov 17 buyers had viewed the category before the sale began, against 13.1% of ordinary buyers.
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

**Recommendation:** push for the second purchase. Start with new buyers; if the test pays for itself, extend it to recent one-time buyers (34% of all buyers).

- **Hypothesis:** a coupon that expires 7 days after a first purchase gives buyers a reason to come back, so more of them make a second purchase.
- **Primary metric:** 30-day repeat purchase rate
- **Guardrails:** GMV per buyer after the coupon cost, unsubscribe rate, third purchases without a coupon
- **Break-even:** 15.8% of first-time buyers already return within 7 days and would use the coupon too, so a 10% coupon needs about +1.8 points to break even on GMV, and more to break even on profit (margin is not in the data)
- **Unit & split:** user-level, 50/50
- **Sample size (illustrative):** about 9K buyers per arm to detect +2 percentage points from a 35% baseline (α = 0.05, power = 0.8). That baseline includes the sale, so an ordinary month may be lower. GMV per buyer varies more and needs a larger group.
- **Duration:** about 1 week of enrolment at the ~58K new buyers seen in a normal week, plus a 30-day follow-up for the main metric and 60 days for later purchases

## 8. Limitations

- Only a few months of data, so long-term retention and seasonality aren't visible.
- The first and last weeks are partial; they are flagged in the outputs and excluded from trend conclusions.
- No marketing, device or acquisition-channel data, so drop-offs can be located but not fully explained.
- The cart event was under-logged until Nov 7: 42–69% of purchase sessions had no cart event on those days, against about 1% on normal days afterwards. Cart metrics from before Nov 8 are not used.
- Purchase events are missing from Nov 14 18:09 to Nov 16 08:32 and from Nov 16 15:34 to Nov 17 03:43, during the sale. Sale buyers are therefore undercounted.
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
