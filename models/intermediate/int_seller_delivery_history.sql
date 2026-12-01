-- Running delivery track record per seller: one row per (seller, delivery timestamp).
-- fct_deliveries joins this "as of" each new order's purchase time, so a seller's history only
-- includes orders that had already been delivered then (no leakage of future outcomes).
-- Several orders can be delivered at the exact same timestamp, so they are collapsed into one
-- row; otherwise the as-of join would pick one of the tied rows arbitrarily.
with deliveries as (
    select
        s.main_seller_id                                                        as seller_id,
        o.delivered_at,
        count(*)                                                                as delivered,
        count(*) filter (where o.delivered_at > o.estimated_delivery_at + interval 1 day)
                                                                                as late
    from {{ ref('stg_orders') }} o
    join {{ ref('int_order_shipments') }} s using (order_id)
    where o.order_status = 'delivered'
      and o.delivered_at is not null
      and o.estimated_delivery_at is not null
    group by all
)
select
    seller_id,
    delivered_at,
    delivered                                                                   as delivered_at_this_time,
    sum(delivered) over w                                                       as delivered_orders,
    sum(late) over w                                                            as late_orders
from deliveries
window w as (
    partition by seller_id
    order by delivered_at
    rows between unbounded preceding and current row
)
