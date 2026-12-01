-- Grain: one row per order item. Use for revenue by product / category / seller.
select
    i.order_item_key,
    i.order_id,
    i.order_item_id,
    c.customer_unique_id                       as customer_key,
    i.product_id                               as product_key,
    i.seller_id                                as seller_key,
    cast(o.purchased_at as date)               as order_date,
    o.order_status,
    o.is_valid_sale,
    i.price,
    i.freight_value,
    i.price + i.freight_value                  as item_total
from {{ ref('stg_order_items') }} i
join {{ ref('stg_orders') }} o using (order_id)
join {{ ref('stg_customers') }} c using (customer_id)
