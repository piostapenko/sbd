SET search_path TO dz1;
--2а
WITH funnel AS (
    SELECT
        event_type,
        COUNT(DISTINCT customer_id) AS customers
    FROM events
    WHERE event_type IN ('view', 'cart', 'order')
    GROUP BY event_type
),
ordered AS (
    SELECT
        event_type,
        CASE event_type
            WHEN 'view'  THEN 1
            WHEN 'cart'  THEN 2
            WHEN 'order' THEN 3
        END AS step_num,
        customers
    FROM funnel
),
calc AS (
    SELECT
        step_num AS step,
        event_type,
        customers,
        ROUND(100.0 * customers / LAG(customers) OVER (ORDER BY step_num), 2) AS conv_prev,
        ROUND(100.0 * customers / FIRST_VALUE(customers) OVER (ORDER BY step_num), 2) AS conv_first
    FROM ordered
)
SELECT
    step,
    event_type,
    customers,
    COALESCE(conv_prev, 100.0) AS conv_to_prev,
    conv_first AS conv_to_first
FROM calc
ORDER BY step;

--2b


SET search_path TO dz1;

WITH weekly AS (
    SELECT
        date_trunc('week', created_at)::date AS week,
        COUNT(DISTINCT created_at::date) AS active_days,
        COUNT(DISTINCT customer_id) FILTER (WHERE event_type = 'view')  AS views,
        COUNT(DISTINCT customer_id) FILTER (WHERE event_type = 'cart')  AS carts,
        COUNT(DISTINCT customer_id) FILTER (WHERE event_type = 'order') AS orders
    FROM events
    GROUP BY date_trunc('week', created_at)::date
)
SELECT
    week,
    active_days,
    views,
    carts,
    orders,
    ROUND(100.0 * carts  / NULLIF(views, 0), 2) AS conv_view_cart,
    ROUND(100.0 * orders / NULLIF(carts, 0), 2) AS conv_cart_order,
    ROUND(100.0 * orders / NULLIF(views, 0), 2) AS conv_view_order
FROM weekly
ORDER BY week;


/*
 1. Конверсия минимальна на 2024-12-30, но это нам ничего не дает, потому что неделя неполная.
 Также неделя 2024-09-30 неполная, что дает не совсем корректное представление о данных. Нужно
 считать по полным неделям для корректности
 2.Конверсия по неделям не дает инфы полной, потому что кросс из view в cart меньше вероятности,
 что клиент совершит это действие. Поэтому разный период наблюдение дает разный результат
 */