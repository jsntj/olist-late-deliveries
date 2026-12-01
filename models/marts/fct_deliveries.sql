-- Grain: one row per delivered order. Built for delivery-delay analysis and prediction.
--   * "at purchase" columns are known when the customer checks out -> safe model features
--   * "outcome" columns are only known afterwards -> targets / explanations, never features
with base as (
    select
        o.order_id,
        o.customer_id,
        o.purchased_at,
        o.approved_at,
        o.shipped_at,
        o.delivered_at,
        o.estimated_delivery_at,
        s.main_seller_id,
        s.main_category,
        s.category_count,
        s.shipping_limit_at,
        s.total_weight_kg,
        s.total_volume_l
    from {{ ref('stg_orders') }} o
    join {{ ref('int_order_shipments') }} s using (order_id)
    where o.order_status = 'delivered'
      and o.delivered_at is not null
      and o.estimated_delivery_at is not null
),
with_history as (
    -- Seller's track record as of the moment this order was placed.
    select b.*, h.delivered_orders as prior_seller_orders, h.late_orders as prior_seller_late
    from base b
    asof left join {{ ref('int_seller_delivery_history') }} h
        on h.seller_id = b.main_seller_id
       and b.purchased_at > h.delivered_at
)
select
    -- keys
    b.order_id,
    f.customer_key,
    b.main_seller_id                                                    as seller_key,
    f.order_date,

    -- at purchase: when, what, where
    b.purchased_at,
    month(b.purchased_at)                                               as purchase_month,
    isodow(b.purchased_at)                                              as purchase_dow,
    date_diff('day', cast(b.purchased_at as date), cast(b.estimated_delivery_at as date))
                                                                        as promised_days,
    c.state                                                             as customer_state,
    sl.state                                                            as seller_state,
    c.state = sl.state                                                  as is_same_state,
    -- great-circle distance between seller and customer zip prefixes (km)
    round(2 * 6371 * asin(sqrt(
        pow(sin(radians(cz.lat - sz.lat) / 2), 2)
        + cos(radians(sz.lat)) * cos(radians(cz.lat)) * pow(sin(radians(cz.lng - sz.lng) / 2), 2)
    )), 1)                                                              as distance_km,
    b.main_category,
    b.category_count,
    f.item_count,
    f.items_value,
    f.freight_value,
    round(f.freight_value / nullif(f.order_value, 0), 3)                as freight_share,
    b.total_weight_kg,
    b.total_volume_l,
    coalesce(b.prior_seller_orders, 0)                                  as prior_seller_orders,
    round(b.prior_seller_late / b.prior_seller_orders, 4)               as prior_seller_late_rate,

    -- outcomes: how long each stage took
    date_diff('hour', b.purchased_at, b.approved_at)                    as approval_hours,
    date_diff('day', b.approved_at, b.shipped_at)                       as handling_days,
    date_diff('day', b.shipped_at, b.delivered_at)                      as transit_days,
    f.delivery_days,
    b.shipped_at > b.shipping_limit_at                                  as seller_shipped_late,
    -- a few raw timelines are impossible (e.g. delivered before shipped); flag, don't drop
    coalesce(b.approved_at <= b.shipped_at and b.shipped_at <= b.delivered_at, false)
                                                                        as has_valid_timeline,

    -- outcomes: lateness and satisfaction
    date_diff('day', cast(b.estimated_delivery_at as date), cast(b.delivered_at as date))
                                                                        as days_late,
    f.is_late,
    f.delivery_timing,
    f.delivery_timing_sort,
    f.review_score,
    f.review_score is not null                                          as has_review
from with_history b
join {{ ref('fct_orders') }} f using (order_id)
join {{ ref('stg_customers') }} c on c.customer_id = b.customer_id
join {{ ref('stg_sellers') }} sl on sl.seller_id = b.main_seller_id
left join {{ ref('int_zip_coordinates') }} cz on cz.zip_code_prefix = c.zip_code_prefix
left join {{ ref('int_zip_coordinates') }} sz on sz.zip_code_prefix = sl.zip_code_prefix
