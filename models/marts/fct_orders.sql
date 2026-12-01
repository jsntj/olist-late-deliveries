-- Grain: one row per order. Use for order counts, delivery performance, reviews, payments.
select
    o.order_id,
    c.customer_unique_id                                         as customer_key,
    cast(o.purchased_at as date)                                 as order_date,
    cast(o.delivered_at as date)                                 as delivered_date,
    o.order_status,
    o.is_valid_sale,
    o.order_status = 'delivered'                                as is_delivered,
    o.order_status = 'canceled'                                  as is_canceled,
    case when o.delivered_at is not null
         then o.delivered_at > o.estimated_delivery_at + interval 1 day end
                                                                 as is_late,
    date_diff('day', o.purchased_at, o.delivered_at)             as delivery_days,
    date_diff('day', o.delivered_at, o.estimated_delivery_at)    as days_ahead_of_estimate,
    -- Delivery timing buckets (null when not delivered); _sort gives their display order.
    case when o.delivered_at is null then null
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= 7   then '7+ days early'
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= 0   then '0-6 days early'
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= -3  then '1-3 days late'
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= -10 then '4-10 days late'
         else '11+ days late' end                                as delivery_timing,
    case when o.delivered_at is null then null
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= 7   then 1
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= 0   then 2
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= -3  then 3
         when date_diff('day', o.delivered_at, o.estimated_delivery_at) >= -10 then 4
         else 5 end                                              as delivery_timing_sort,
    coalesce(i.item_count, 0)                                    as item_count,
    -- decimal(18,2): keep money columns at a fixed, sensible precision (sums widen to 38,2).
    cast(coalesce(i.items_value, 0) as decimal(18, 2))           as items_value,
    cast(coalesce(i.freight_value, 0) as decimal(18, 2))         as freight_value,
    cast(coalesce(i.items_value, 0) + coalesce(i.freight_value, 0) as decimal(18, 2))
                                                                 as order_value,
    cast(p.payment_value as decimal(18, 2))                      as payment_value,
    p.main_payment_type,
    p.max_installments,
    coalesce(p.used_voucher, false)                              as used_voucher,
    r.review_score
from {{ ref('stg_orders') }} o
join {{ ref('stg_customers') }} c using (customer_id)
left join {{ ref('int_order_items_agg') }} i using (order_id)
left join {{ ref('int_order_payments') }} p using (order_id)
left join {{ ref('int_order_reviews') }} r using (order_id)
