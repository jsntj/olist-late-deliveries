-- One row per order: what is being shipped, by whom, and the seller's hand-over deadline.
-- Orders with several sellers (~1%) are attributed to the seller with the largest share.
-- Ties are broken by id: arg_max alone picks an arbitrary row on ties, which made the
-- "main seller" change between runs.
with items as (
    select
        i.order_id,
        i.seller_id,
        i.price,
        i.shipping_limit_at,
        coalesce(t.category_name_en, p.category_name_pt, 'unknown')   as category,
        p.weight_g,
        p.length_cm * p.height_cm * p.width_cm                        as volume_cm3
    from {{ ref('stg_order_items') }} i
    left join {{ ref('stg_products') }} p using (product_id)
    left join {{ ref('stg_category_translation') }} t using (category_name_pt)
),
main_seller as (
    select order_id, seller_id as main_seller_id
    from (
        select order_id, seller_id, sum(price) as seller_value
        from items
        group by order_id, seller_id
    )
    qualify row_number() over (partition by order_id order by seller_value desc, seller_id) = 1
),
main_category as (
    select order_id, category as main_category
    from (
        select order_id, category, sum(price) as category_value
        from items
        group by order_id, category
    )
    qualify row_number() over (partition by order_id order by category_value desc, category) = 1
)
select
    i.order_id,
    any_value(m.main_seller_id)                 as main_seller_id,
    any_value(mc.main_category)                 as main_category,
    count(distinct i.category)                  as category_count,
    max(i.shipping_limit_at)                    as shipping_limit_at,
    sum(i.weight_g) / 1000.0                    as total_weight_kg,
    sum(i.volume_cm3) / 1000.0                  as total_volume_l
from items i
join main_seller m using (order_id)
join main_category mc using (order_id)
group by i.order_id
