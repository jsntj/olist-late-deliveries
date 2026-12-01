-- One point per zip prefix. The median is robust to the stray points the raw file contains.
select
    zip_code_prefix,
    median(lat)     as lat,
    median(lng)     as lng
from {{ ref('stg_geolocation') }}
group by zip_code_prefix
