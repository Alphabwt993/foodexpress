create or replace
procedure courier_salary()
language plpgsql as $$
declare
    v_year int := extract(year from current_date);

v_month int := extract(month from current_date);

r record;

v_delivery_count int;

v_commission_sum numeric;

v_amount numeric;

v_new_coefficient numeric(2, 1);

begin
    for r in
select
	courier_id,
	coefficient,
	status
from
	courier loop
        select
	count(*),
	coalesce(sum(commission), 0)
        into
	v_delivery_count,
	v_commission_sum
from
	"order"
where
	courier_id = r.courier_id
	and status = 'доставлен'
	and extract(year from order_timestamp) = v_year
	and extract(month from order_timestamp) = v_month;

v_amount := r.coefficient * v_commission_sum;

insert
	into
	courier_pay (year,
	month,
	courier_id,
	amount,
	coefficient_used)
values (v_year,
v_month,
r.courier_id,
v_amount,
r.coefficient)
        on
conflict (year,
month,
courier_id)
        do
update
set
	amount = excluded.amount,
	coefficient_used = excluded.coefficient_used;

if v_delivery_count <= 150 then v_new_coefficient := 0.1;

elsif v_delivery_count <= 250 then v_new_coefficient := 0.2;

elsif v_delivery_count <= 500 then v_new_coefficient := 0.3;
else v_new_coefficient := 0.5;
end if;

if r.status != 'уволен' then
            update
	courier
set
	coefficient = v_new_coefficient
where
	courier_id = r.courier_id;
end if;
end loop;
end;

$$;

create or replace
function check_payment_amount() returns trigger as $$
declare
    v_total_amount numeric(9, 2);

begin
    select
	total_amount
into
	v_total_amount
from
	"order"
where
	order_id = new.order_id;

if new.amount != v_total_amount then
        raise exception 'сумма платежа % не равна total_amount заказа %',
new.amount,
v_total_amount;
end if;

return new;
end;

$$ language plpgsql;

create trigger trg_check_payment_amount
before
insert
	or
update
	on
	payment
for each row execute function check_payment_amount();
