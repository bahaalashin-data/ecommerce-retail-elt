WITH transactions AS (
    SELECT * FROM {{ ref('stg_retail_transactions') }}
),

-- 1. تحديد شهر أول عملية شراء لكل عميل (Cohort Month)
customer_cohort AS (
    SELECT
        customer_id,
        DATE_TRUNC('month', MIN(invoice_date))::DATE AS cohort_month
    FROM transactions
    GROUP BY customer_id
),

-- 2. تحديد الشهور اللي كل عميل اشترى فيها وحساب الفرق بالشهور (Month Number: 0, 1, 2...)
customer_activities AS (
    SELECT DISTINCT
        t.customer_id,
        c.cohort_month,
        DATE_TRUNC('month', t.invoice_date)::DATE AS activity_month,
        (
            (EXTRACT(YEAR FROM DATE_TRUNC('month', t.invoice_date)) - EXTRACT(YEAR FROM c.cohort_month)) * 12
            + (EXTRACT(MONTH FROM DATE_TRUNC('month', t.invoice_date)) - EXTRACT(MONTH FROM c.cohort_month))
        )::INTEGER AS cohort_index
    FROM transactions t
    INNER JOIN customer_cohort c
        ON t.customer_id = c.customer_id
),

-- 3. حساب حجم كل مجموعة في الشهر صفر (Cohort Size)
cohort_size AS (
    SELECT
        cohort_month,
        COUNT(DISTINCT customer_id) AS initial_customers
    FROM customer_cohort
    GROUP BY cohort_month
),

-- 4. تجميع عدد العملاء اللي رجعوا يشتروا في كل شهر لاحق
retention_counts AS (
    SELECT
        cohort_month,
        cohort_index,
        COUNT(DISTINCT customer_id) AS retained_customers
    FROM customer_activities
    GROUP BY cohort_month, cohort_index
)

-- 5. النتيجة النهائية: عدد العملاء ونسبة الاحتفاظ بيهم (%)
SELECT
    r.cohort_month,
    s.initial_customers,
    r.cohort_index,
    r.retained_customers,
    ROUND((r.retained_customers::NUMERIC / s.initial_customers) * 100, 2) AS retention_rate_pct
FROM retention_counts r
INNER JOIN cohort_size s
    ON r.cohort_month = s.cohort_month
ORDER BY r.cohort_month, r.cohort_index
