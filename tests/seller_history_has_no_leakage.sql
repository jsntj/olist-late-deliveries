-- The seller track record in fct_deliveries must only count orders that were already
-- delivered when the new order was placed. Recompute it the slow way from orders and compare.
with delivered as (
    select s.main_seller_id as seller_id, o.order_id, o.delivered_at
    from {{ ref('stg_orders') }} o
    join {{ ref('int_order_shipments') }} s using (order_id)
    where o.order_status = 'delivered'
      and o.delivered_at is not null
      and o.estimated_delivery_at is not null
),
recomputed as (
    select d.order_id, count(p.order_id) as expected_prior_orders
    from {{ ref('fct_deliveries') }} d
    left join delivered p
        on p.seller_id = d.seller_key
       and p.delivered_at < d.purchased_at
    group by d.order_id
)
select d.order_id, d.prior_seller_orders, r.expected_prior_orders
from {{ ref('fct_deliveries') }} d
join recomputed r using (order_id)
where d.prior_seller_orders <> r.expected_prior_orders
