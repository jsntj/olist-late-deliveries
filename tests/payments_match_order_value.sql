-- What customers paid should match items + freight. ~900 orders don't (mostly overpaid by
-- R$70-85, with or without installments) and I haven't found why yet, so this only warns.
{{ config(severity = 'warn') }}
select order_id, order_value, payment_value
from {{ ref('fct_orders') }}
where payment_value is not null
  and abs(payment_value - order_value) > 1.00
  and not used_voucher
