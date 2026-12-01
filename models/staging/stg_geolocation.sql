-- One row per raw geolocation point (many per zip prefix).
-- A few points are far outside Brazil (bad geocoding); drop them with a bounding box.
select
    lpad(cast(geolocation_zip_code_prefix as varchar), 5, '0')  as zip_code_prefix,
    cast(geolocation_lat as double)                             as lat,
    cast(geolocation_lng as double)                             as lng,
    upper(trim(geolocation_state))                              as state
from {{ source('olist', 'olist_geolocation_dataset') }}
where geolocation_lat between -34.0 and 5.5
  and geolocation_lng between -74.0 and -34.0
