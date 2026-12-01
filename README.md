# Why are Olist orders late?

The Olist dataset (about 100k orders from a Brazilian marketplace, 2016-2018) is mostly used for
sales dashboards. I wanted to use it for one question instead: **late deliveries**. How much do
they hurt reviews, where do they come from, and could you see a late order coming at checkout?

The project has two parts:

1. A small warehouse built with dbt and DuckDB that turns the raw CSVs into tested tables.
2. A notebook, [`analysis/delivery_delays.ipynb`](analysis/delivery_delays.ipynb), with the
   analysis. There's also an [HTML export](analysis/delivery_delays.html) if you don't want to
   run anything.

[![dbt build](https://github.com/jsntj/olist-late-deliveries/actions/workflows/ci.yml/badge.svg)](https://github.com/jsntj/olist-late-deliveries/actions/workflows/ci.yml)

## What I found

A late order (one that arrives after the promised date) gets about 2 stars less on average.
Controlling for basket size, category and state doesn't change that much. Late orders are only 7%
of reviewed orders, but a third of all 1 and 2 star reviews.

Lateness isn't a steady background rate. In a normal month around 4% of orders were late. In
Nov 2017 it was 12%, and in Feb and Mar 2018 it was 14% and 19%, in every big state at the same
time. Olist's delivery promise barely moved during those months.

Most of the delay happens after the seller hands the parcel over. In late orders, the carrier leg
took a median of 26 days, against 7 for on-time orders, and in about 7 out of 10 late orders the
seller had shipped on time. Distance matters too: under 250 km, 4.6% of orders were late; over
2,000 km, 12%. The North-East states (AL, MA, SE, PI, CE) were the worst at 13-21%.

I also tried to predict late orders using only what's known at checkout. It works a bit: the
riskiest 10% of orders contain 27% of the late ones, about 3x better than picking at random
(ROC AUC around 0.72). What surprised me is that a logistic regression on just two columns
(promised days and distance) did as well as gradient boosting on everything. My reading: most of
what makes an order late happens after checkout, so there isn't much more to squeeze out of
checkout data.

If I were Olist, I wouldn't just promise longer delivery times. The promise is already about
twice the real delivery time on average. I'd set it per route and adjust it when transit times on
that route start rising, and message customers on the riskiest orders before they're late.

These numbers come from observational data. The review effect is a strong association, not the
result of an experiment.

## Things that went wrong along the way

- **The seller history test kept failing with a different count every run.** I built
  `prior_seller_late_rate` (a seller's late rate using only orders delivered before the new
  order was placed) and wrote a test that recomputes it the slow way. The test failed with 1,854,
  then 1,193, then 817 mismatches. The cause: for orders with two sellers at the same value,
  `arg_max` picks one arbitrarily, so the "main seller" changed between runs. I now break ties by
  id. I also had to collapse deliveries with identical timestamps, otherwise the as-of join
  picked one of them at random.
- **My guess about the model was wrong.** When gradient boosting didn't beat the simple model, I
  assumed the three bad months were confusing it and retrained without them. It got worse (AUC
  about 0.66), so those months were useful, not noise. That experiment is kept in the notebook.
- **About 900 orders were paid more than items + freight**, usually by R$70-85. I expected
  installment interest, but over a third of them have no installments, and I couldn't find
  the reason in the data. That test is a warning, not an error, for now.

## How the warehouse is built

```mermaid
flowchart LR
    A[raw CSVs] --> B[staging]
    B --> C[intermediate]
    C --> D[marts]
    D --> E[notebook]
```

- `staging`: one view per source file. Renaming, casting, trimming, nothing clever.
- `intermediate`: deduplicating reviews, rolling items and payments up to the order, a point
  per zip code for distances, and each seller's running delivery record.
- `marts`: the tables the analysis reads, materialized in `olist_dwh.duckdb`.

The table the notebook uses is `marts.fct_deliveries`: one row per delivered order. I kept the
columns in two groups, things known at checkout (promised days, distance, basket, the seller's
record so far) and things only known afterwards (time spent in each stage, days late, review).
Only the first group is allowed into the model.

There's also a regular star schema (`fct_orders`, `fct_order_items`, `dim_customer`,
`dim_product`, `dim_seller`, `dim_date`). It's where I started, and it's still useful for other
questions about the data.

A few decisions worth knowing about:

- `customer_id` in the raw data is new on every order. The real customer is `customer_unique_id`,
  and `dim_customer` is built on that.
- Late means delivered on a later day than the promised date. The promise is stored as midnight,
  so the check is `delivered_at > estimated_delivery_at + 1 day`; arriving on the promised day
  itself counts as on time.
- Some reviews are duplicated or there are several per order. I keep the latest one.
- Canceled and unavailable orders are flagged `is_valid_sale = false` in one place
  (`stg_orders`) rather than filtered separately in each model.
- Distance is the straight-line distance between the seller's and customer's zip prefixes, using
  the median of the geolocation points for each prefix. The raw file has a few points outside
  Brazil, which I drop.

`dbt build` runs 45 tests, including on every push through GitHub Actions. CI doesn't have the
real data, so `scripts/make_sample_data.py` generates a small fake dataset with the same columns.

## Running it

You'll need Python 3.10 or newer.

```powershell
python -m venv .venv
.venv\Scripts\activate          # Mac/Linux: source .venv/bin/activate
pip install -r requirements.txt
```

Download the [Olist dataset from Kaggle](https://www.kaggle.com/datasets/olistbr/brazilian-ecommerce)
and put the CSVs in `data/raw/`. Then:

```powershell
dbt build --profiles-dir .
```

For the notebook:

```powershell
pip install -r requirements-analysis.txt
jupyter lab analysis/delivery_delays.ipynb
```

No Kaggle account? `python scripts/make_sample_data.py --out data/raw` makes fake data that the
whole pipeline runs on (the numbers just won't mean anything).

## What I'd do next

- Check whether a weekly alert on transit times would have caught the Feb 2018 wave early.
- Look into the overpaid orders.
- A seller scorecard. A few sellers have far more late orders than their volume explains.
