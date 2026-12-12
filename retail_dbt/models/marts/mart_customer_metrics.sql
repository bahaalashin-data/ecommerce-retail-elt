WITH transactions AS (
    SELECT * FROM {{ ref('stg_retail_transactions') }}
),

-- 1. بنجيب آخر تاريخ موجود في الداتا كلها كمرجع لحساب فترة الانقطاع (لأن الداتا تاريخية من 2009 لـ 2011)
dataset_max_date AS (
    SELECT MAX(invoice_date) AS max_date FROM transactions
),

latest_customer_country AS (
    SELECT DISTINCT ON (customer_id)
        customer_id,
        country
    FROM transactions
    WHERE country IS NOT NULL AND country <> ''
    ORDER BY customer_id, invoice_timestamp DESC NULLS LAST, invoice_id DESC, country
),

customer_summary AS (
    SELECT
        t.customer_id,
        c.country,
        MIN(t.invoice_date) AS first_purchase_date,
        MAX(t.invoice_date) AS last_purchase_date,
        COUNT(DISTINCT t.invoice_id) AS total_orders,
        SUM(t.quantity) AS total_items_purchased,
        SUM(t.total_amount) AS lifetime_value,

        -- متوسط قيمة الطلب لكل عميل (Customer AOV)
        ROUND(SUM(t.total_amount) / NULLIF(COUNT(DISTINCT t.invoice_id), 0), 2) AS customer_aov,

        -- عدد الأيام اللي عدّت من آخر مرة العميل اشترى فيها لحد آخر يوم في الداتا
        (m.max_date - MAX(t.invoice_date)) AS days_since_last_purchase

    FROM transactions t
    CROSS JOIN dataset_max_date m
    LEFT JOIN latest_customer_country c
        ON t.customer_id = c.customer_id
    GROUP BY t.customer_id, c.country, m.max_date
)

SELECT
    *,
    -- 2. تحديد حالة العميل (Churn Flag): لو العميل مشتراش بقاله أكتر من 90 يوم يعتبر Churned
    CASE 
        WHEN days_since_last_purchase > 90 THEN TRUE
        ELSE FALSE
    END AS is_churned,

    -- 3. تصنيف العملاء لشرائح (Customer Segmentation) مفيدة جدًا في الداشبورد
    CASE 
        WHEN days_since_last_purchase > 90 THEN 'Churned'
        WHEN total_orders = 1 THEN 'New / One-Time'
        WHEN lifetime_value >= 2000 AND total_orders >= 5 THEN 'VIP / Loyal'
        ELSE 'Active Regular'
    END AS customer_segment

FROM customer_summary
ORDER BY lifetime_value DESC
