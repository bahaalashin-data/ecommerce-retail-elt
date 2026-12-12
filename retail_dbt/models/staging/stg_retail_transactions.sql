WITH raw_data AS (
    SELECT * FROM {{ source('raw_retail', 'online_retail_raw') }}
),

cleaned AS (
    SELECT
        -- 1. Normalize and clean text fields
        TRIM(CAST(invoice AS TEXT)) AS invoice_id,
        TRIM(CAST(stockcode AS TEXT)) AS stock_code,
        COALESCE(TRIM(CAST(description AS TEXT)), 'Unknown Product') AS product_description,
        TRIM(CAST(country AS TEXT)) AS country,

        -- 2. Clean customer IDs and cast them to text (the source data appends a decimal .0 to customer IDs)
        REPLACE(CAST(customer_id AS TEXT), '.0', '') AS customer_id,

        -- 3. Convert the invoice date and time
        CAST(invoicedate AS TIMESTAMP) AS invoice_timestamp,
        DATE(CAST(invoicedate AS TIMESTAMP)) AS invoice_date,

        -- 4. Convert quantities and prices, and calculate the line total
        CAST(quantity AS INTEGER) AS quantity,
        CAST(price AS NUMERIC(10, 2)) AS unit_price,
        ROUND(CAST(quantity AS NUMERIC) * CAST(price AS NUMERIC), 2) AS total_amount,

        -- 5. Flag cancelled invoices (cancelled invoices start with C)
        CASE 
            WHEN TRIM(CAST(invoice AS TEXT)) LIKE 'C%' THEN TRUE 
            ELSE FALSE 
        END AS is_cancelled

    FROM raw_data
    WHERE 
        customer_id IS NOT NULL           -- Exclude orders without a registered customer (important for cohort and churn analysis)
        AND quantity > 0                  -- Keep positive sales lines; returns are excluded from gross sales
        AND price > 0                     -- Exclude free samples and pricing errors
        AND TRIM(CAST(invoice AS TEXT)) NOT LIKE 'C%' -- Exclude cancelled invoices
)

SELECT * FROM cleaned
