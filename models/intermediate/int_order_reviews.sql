-- Keep only the latest review per order (the raw data has duplicates).
select order_id, review_id, review_score, review_comment, review_created_at
from {{ ref('stg_reviews') }}
qualify row_number() over (
    partition by order_id
    order by review_answered_at desc nulls last, review_created_at desc, review_id
) = 1
