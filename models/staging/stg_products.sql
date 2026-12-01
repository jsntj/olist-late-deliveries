-- Note: the raw column names really are misspelled ("lenght") in the source.
select
    product_id,
    nullif(trim(product_category_name), '')     as category_name_pt,
    cast(product_photos_qty as integer)         as photos_qty,
    cast(product_weight_g as integer)           as weight_g,
    cast(product_length_cm as integer)          as length_cm,
    cast(product_height_cm as integer)          as height_cm,
    cast(product_width_cm as integer)           as width_cm
from {{ source('olist', 'olist_products_dataset') }}
