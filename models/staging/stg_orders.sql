-- One row per order. Clean types and names.
select
    order_id,
    customer_id,
    lower(trim(order_status))                                as order_status,
    -- Single definition of a "real sale": everything except canceled / unavailable orders.
    lower(trim(order_status)) not in ('canceled', 'unavailable') as is_valid_sale,
    try_cast(order_purchase_timestamp       as timestamp)    as purchased_at,
    try_cast(order_approved_at              as timestamp)    as approved_at,
    try_cast(order_delivered_carrier_date   as timestamp)    as shipped_at,
    try_cast(order_delivered_customer_date  as timestamp)    as delivered_at,
    try_cast(order_estimated_delivery_date  as timestamp)    as estimated_delivery_at
from {{ source('olist', 'olist_orders_dataset') }}
