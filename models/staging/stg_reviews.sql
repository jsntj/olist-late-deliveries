-- One row per review. The raw file contains duplicate review_ids and orders with
-- several reviews; deduplication happens in int_order_reviews.
select
    review_id,
    order_id,
    cast(review_score as integer)                    as review_score,
    nullif(trim(review_comment_message), '')         as review_comment,
    try_cast(review_creation_date as timestamp)      as review_created_at,
    try_cast(review_answer_timestamp as timestamp)   as review_answered_at
from {{ source('olist', 'olist_order_reviews_dataset') }}
