SET search_path TO dz1;

WITH first_purchase AS (
    SELECT customer_id,
           date_trunc('month', MIN(created_at))::date AS cohort_month
    FROM orders
    WHERE status <> 'cancelled'
    GROUP BY customer_id
),
cohort_size AS (
    SELECT cohort_month, COUNT(*) AS cohort_size
    FROM first_purchase
    GROUP BY cohort_month
),
max_month AS (
    SELECT date_trunc('month', MAX(created_at))::date AS last_month
    FROM orders
),
activity AS (
    SELECT DISTINCT customer_id,
           date_trunc('month', created_at)::date AS activity_month
    FROM orders
    WHERE status <> 'cancelled'
),
mobs AS (
    SELECT fp.cohort_month,
           cs.cohort_size,
           date_part('year',  age(a.activity_month, fp.cohort_month)) * 12
         + date_part('month', age(a.activity_month, fp.cohort_month)) AS mob,
           COUNT(DISTINCT a.customer_id) AS active_cnt
    FROM first_purchase fp
    JOIN cohort_size cs ON cs.cohort_month = fp.cohort_month
    JOIN activity a ON a.customer_id = fp.customer_id
    WHERE a.activity_month >= fp.cohort_month
    GROUP BY fp.cohort_month, cs.cohort_size, mob
),
grid AS (
    SELECT cs.cohort_month,
           cs.cohort_size,
           g.mob,
           CASE WHEN cs.cohort_month + (g.mob || ' month')::interval > mm.last_month
                THEN NULL
                ELSE COALESCE(m.active_cnt, 0)
           END AS active_cnt
    FROM cohort_size cs
    CROSS JOIN generate_series(0, 6) AS g(mob)
    CROSS JOIN max_month mm
    LEFT JOIN mobs m
      ON m.cohort_month = cs.cohort_month
     AND m.mob = g.mob
)
SELECT
    cohort_month,
    cohort_size,
    100.0 AS m0,
    ROUND(100.0 * MAX(CASE WHEN mob = 1 THEN active_cnt END) / cohort_size, 1) AS m1,
    ROUND(100.0 * MAX(CASE WHEN mob = 2 THEN active_cnt END) / cohort_size, 1) AS m2,
    ROUND(100.0 * MAX(CASE WHEN mob = 3 THEN active_cnt END) / cohort_size, 1) AS m3,
    ROUND(100.0 * MAX(CASE WHEN mob = 4 THEN active_cnt END) / cohort_size, 1) AS m4,
    ROUND(100.0 * MAX(CASE WHEN mob = 5 THEN active_cnt END) / cohort_size, 1) AS m5,
    ROUND(100.0 * MAX(CASE WHEN mob = 6 THEN active_cnt END) / cohort_size, 1) AS m6
FROM grid
GROUP BY cohort_month, cohort_size
ORDER BY cohort_month;

/*
1. По весенним клиентам видно, что значения выше, но из этого нельзя сделать вывод о более качественном удержании клиентов.
Осенние клиенты еще не вызрели по мобам из-за разницы длины наблюдения, что может создавать шум в данных.
2. Ухудшатся показатели удержания. Нужно ли какую-то методику прогнозного значения добавлять или оставлять NULL.
*/