WITH transactions AS (
    -- بنسحب الداتا النضيفة من طبقة staging باستخدام دالة ref
    SELECT * FROM {{ ref('stg_retail_transactions') }}
),

monthly_summary AS (
    SELECT
        -- 1. تجميع التاريخ لأول يوم في كل شهر (مثلاً 2010-12-01) عشان يسهل رسمه في Power BI
        DATE_TRUNC('month', invoice_date)::DATE AS sales_month,
        country,

        -- 2. المقاييس الأساسية
        COUNT(DISTINCT invoice_id) AS total_orders,
        COUNT(DISTINCT customer_id) AS active_customers,
        SUM(quantity) AS total_items_sold,
        SUM(total_amount) AS total_revenue,

        -- 3. حساب متوسط قيمة الطلب (AOV = إجمالي الإيرادات / عدد الطلبات)
        ROUND(
            SUM(total_amount) / NULLIF(COUNT(DISTINCT invoice_id), 0), 
            2
        ) AS average_order_value

    FROM transactions
    GROUP BY 1, 2
)

SELECT * FROM monthly_summary
ORDER BY sales_month, total_revenue DESC
