
# End-to-End E-Commerce Retail ELT Pipeline

An end-to-end data pipeline that extracts retail transactions from Kaggle, loads them into Supabase, transforms and tests analytics models with dbt, and prepares CSV exports for Power BI.

---

## Data Architecture

```text
Kaggle API
    |
    v
ingest_data.py ---> Supabase: raw.online_retail_raw
                            |
                            v
                     dbt staging view
                            |
                            v
                     dbt analytics marts
                            |
                 export marts as local CSV files
                            |
                            v
                Power BI imports the local CSV files
```

---

## Tech Stack

**Data Source:** Kaggle API (`Online Retail II UCI` - 1M+ transactional rows)
**Ingestion (EL):** Python (`kaggle`, `pandas`, `SQLAlchemy`, `psycopg2-binary`, `python-dotenv`)
**Cloud Data Warehouse:** PostgreSQL hosted on **Supabase**
**Data Transformation & Testing (T):** dbt Core (`dbt-postgres`)
**BI & Visualization:** Power BI Desktop using local CSV exports

---

## Project Structure

```text
ecommerce-retail-elt/
├── retail_dbt/                 # dbt Core transformation project
│   ├── assets/
│   │   └── dbt_lineage.png
│   ├── models/
│   │   ├── staging/            # Data cleaning, type casting, and deduplication
│   │   │   ├── sources.yml
│   │   │   ├── stg_retail_transactions.sql
│   │   │   └── schema.yml
│   │   └── marts/              # Business-ready analytical tables
│   │       ├── mart_monthly_sales.sql
│   │       ├── mart_customer_metrics.sql
│   │       ├── mart_cohort_retention.sql
│   │       └── schema.yml
│   ├── dbt_project.yml
│   ├── profiles.yml.example
│   └── requirements.txt        # dbt dependencies
├── data/                       # Downloaded source data (ignored by Git)
├── exports/                    # Local mart CSV exports (ignored by Git)
├── ingest_data.py              # Automated Kaggle-to-Supabase ingestion script
├── requirements.txt            # Pipeline dependencies
├── .gitignore                  # Excludes secrets (.env), virtual env, and raw data
└── README.md
```

---

## Pipeline Stages & Business Logic

### 1. Automated Extraction & Loading (`ingest_data.py`)
* Authenticates securely via environment variables (`.env`) using the Kaggle API.
* Downloads and extracts `online_retail_II.csv` (**1,067,371 rows**), standardizes column names, and batch-loads the raw dataset into `raw.online_retail_raw` on Supabase.
* The upload uses `if_exists="replace"` and replaces the raw table. Do not rerun ingestion when you only need to rebuild dbt models.

### 2. Staging Layer (`models/staging/`)
**`stg_retail_transactions` (View):** Cleans string fields, formats `customer_id`, casts timestamps and monetary values (`NUMERIC(10, 2)`), calculates line-item sales, and filters out cancelled invoices (`C%`), null customer IDs, returns/non-positive quantities, and non-positive prices. Revenue metrics therefore represent **gross sales before returns**, not net revenue.

### 3. Analytics Marts (`models/marts/`)
**`mart_monthly_sales` (Table):** Aggregates monthly gross sales before returns, order volume, active customers, and **Average Order Value (AOV)** segmented by country.
**`mart_customer_metrics` (Table):** Computes gross Customer Lifetime Value (LTV), purchase frequency, recency, customer segmentation (`VIP / Loyal`, `Active Regular`, `New / One-Time`, `Churned`), and a **90-day inactivity Churn flag**. Customer country comes from their latest transaction with a non-empty country.
**`mart_cohort_retention` (Table):** Tracks monthly customer cohorts from their first purchase (`cohort_index = 0`) across subsequent months to measure retention rates (`%`).

### 4. Data Quality Testing & Lineage (`dbt test` & `dbt docs`)
* Enforced **9 automated schema tests** (`not_null` and `unique` constraints) across staging and mart models to guarantee data integrity before BI consumption.

![dbt Data Lineage Graph](retail_dbt/assets/dbt_lineage.png)

---

##  Power BI Executive Dashboard

The Power BI dashboard uses **local CSV files exported from Supabase**. It does not connect directly to Supabase.

Export these dbt models from the `analytics` schema and save them in `exports/`:

| Supabase table | Local CSV file |
| --- | --- |
| `analytics.mart_monthly_sales` | `mart_monthly_sales.csv` |
| `analytics.mart_customer_metrics` | `mart_customer_metrics.csv` |
| `analytics.mart_cohort_retention` | `mart_cohort_retention.csv` |

Import the CSV files into Power BI to build revenue, AOV, customer churn, and cohort-retention visuals. Replace the local CSV files with fresh exports when you want to refresh the dashboard.

![Power BI Executive Dashboard](retail_dbt/assets/ecommerce-retail-elt_dashboard.png)

---

##  How to Run Locally

1. **Clone the repository:**
   ```bash
   git clone https://github.com/bahaalashin-data/ecommerce-retail-elt.git
   cd ecommerce-retail-elt
   ```

2. **Set up virtual environment & install dependencies:**
   ```powershell
   python -m venv venv
   .\venv\Scripts\Activate.ps1
   python -m pip install -r requirements.txt
   ```

3. **Configure environment variables:**
   Create a `.env` file in the repository root with your credentials:
   ```env
   KAGGLE_API_TOKEN=your_kaggle_token
   DB_USER=your_supabase_session_pooler_user
   DB_PASSWORD=your_supabase_password
   DB_HOST=your_supabase_session_pooler_host
   DB_PORT=5432
   DB_NAME=postgres
   ```
   Use the connection details shown for the Supabase Session Pooler. Keep `.env` local and never commit credentials.

4. **Run the ingestion pipeline:**
   ```bash
   python ingest_data.py
   ```

5. **Configure dbt:**
   From `retail_dbt`, copy the example profile into dbt's user-level configuration directory. The profile reads the same `DB_*` values from the root `.env` file:
   ```powershell
   cd retail_dbt
   New-Item -ItemType Directory -Force "$HOME\.dbt" | Out-Null
   Copy-Item .\profiles.yml.example "$HOME\.dbt\profiles.yml"
   ```
   dbt does not load `.env` by itself, so run dbt through `python-dotenv`:
   ```powershell
   python -m dotenv -f ..\.env run -- dbt debug
   ```

6. **Run dbt models & data quality tests:**
   ```bash
   python -m dotenv -f ..\.env run -- dbt build
   ```

`dbt build` builds the staging view and recreates the full analytics mart tables, then runs their data quality tests. The marts are not incremental, so dbt recalculates them from the existing `raw.online_retail_raw` table on each run. It does not download or upload the Kaggle source data; run `ingest_data.py` only when you intentionally want to replace the raw table.
