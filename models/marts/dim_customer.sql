-- One row per real customer (customer_unique_id), with their most recent location.
with customer_orders as (
    select c.*, o.order_id, o.purchased_at, o.is_valid_sale
    from {{ ref('stg_customers') }} c
    left join {{ ref('stg_orders') }} o using (customer_id)
)
select
    customer_unique_id                      as customer_key,
    zip_code_prefix,
    city,
    state,
    min(purchased_at) over w_all            as first_order_at,
    -- Count only real sales (canceled / unavailable excluded), and never count a missing order.
    count(order_id) filter (where is_valid_sale) over w_all  as lifetime_orders
from customer_orders
window w_all as (partition by customer_unique_id)
qualify row_number() over (
    partition by customer_unique_id order by purchased_at desc nulls last, customer_id
) = 1
