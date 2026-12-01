-- customer_id is a new id per order; customer_unique_id is the real person.
select
    customer_id,
    customer_unique_id,
    lpad(cast(customer_zip_code_prefix as varchar), 5, '0')  as zip_code_prefix,
    lower(trim(customer_city))                               as city,
    upper(trim(customer_state))                              as state
from {{ source('olist', 'olist_customers_dataset') }}
