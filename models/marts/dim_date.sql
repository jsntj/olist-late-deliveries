-- Calendar dimension: one row per day of the dataset's date range.
with days as (
    select cast(unnest(generate_series(
        date '{{ var("date_start") }}', date '{{ var("date_end") }}', interval 1 day
    )) as date) as date
)
select
    date,
    cast(strftime(date, '%Y%m%d') as integer)    as date_key,
    year(date)                                   as year,
    quarter(date)                                as quarter,
    'Q' || quarter(date)                         as quarter_name,
    month(date)                                  as month,
    monthname(date)                              as month_name,
    strftime(date, '%Y-%m')                      as year_month,
    year(date) * 100 + month(date)               as year_month_sort,
    weekofyear(date)                             as iso_week,
    isodow(date)                                 as day_of_week,
    dayname(date)                                as day_name,
    isodow(date) in (6, 7)                       as is_weekend
from days
