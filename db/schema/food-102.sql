create or replace
procedure insert_test_data(value int)
language plpgsql as $$
declare
-- Массивы для хранения ID базовых сущностей
v_clients uuid[] := array[]::uuid[];

v_couriers uuid[] := array[]::uuid[];

v_categories uuid[] := array[]::uuid[];

v_restaurant_addresses uuid[] := array[]::uuid[];

v_client_addresses uuid[] := array[]::uuid[];

v_restaurants uuid[] := array[]::uuid[];

v_orders uuid[] := array[]::uuid[];

v_order_restaurants uuid[] := array[]::uuid[];

v_order_clients uuid[] := array[]::uuid[];

v_order_totals numeric[] := array[]::numeric[];
-- Рабочие переменные
v_id uuid;

v_idx int;

v_price numeric;

v_now timestamp := localtimestamp;
-- Курьеры
v_courier_status courier_status;

v_hire_date date;

v_dismissal_date date;

v_has_active boolean := false;
-- Заказ
v_selected_products uuid[];

v_selected_quantities numeric[];

v_selected_prices numeric[];

v_product_count int;

v_order_amount numeric;

v_commission numeric;

v_total numeric;

v_factor numeric;
-- Метаданные заказа
v_order_ts timestamp;

v_delivery_ts timestamp;

v_order_status order_status;
-- Расписание
v_work_start time;

v_work_end time;
-- Платежи
v_attempts int;

v_success_idx int;

v_payment_status payment_status;

v_order_pay_status pay_status;
-- Выплаты
v_month_start date;

v_sum_commission numeric;

v_pay_amount numeric;

v_delivery_count int;

v_new_coefficient numeric;

v_cur_coefficient numeric;
-- Кэш меню
v_products_cache jsonb := '{}'::jsonb;

v_cached_item jsonb;
-- Отзывы
v_review_type review_entity_type;

v_review_entity uuid;

v_address uuid;

i int;

j int;

begin
    if value < 1 then
        raise exception 'insert_test_data: value must be >= 1 (got %)',
value;
end if;
-- ============================================================
-- 1. PRODUCT_CATEGORY
-- ============================================================
    for i in 1.. value loop
        insert
	into
	product_category (product_category_id,
	product_category_name)
values (exts.uuid_generate_v4(),
-- Обрезаем до 90 символов, оставляя место для '_' и 8 символов UUID
                left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 90) 
                || '_' || left(exts.uuid_generate_v4()::text, 8))
        returning product_category_id
into
	v_id;

v_categories := array_append(v_categories, v_id);
end loop;
-- ============================================================
-- 2. COURIER
-- ============================================================
    for i in 1.. value loop
        v_hire_date := current_date - floor(random() * 180)::int;

if i = 1 then
            v_courier_status := (enum_range(null::courier_status))[floor(random() * 3)::int + 1];
else
            v_courier_status := (enum_range(null::courier_status))[floor(random() * cardinality(enum_range(null::courier_status)))::int + 1];
end if;

if v_courier_status = 'уволен'::courier_status then
            v_dismissal_date := v_hire_date + floor(random() * greatest((current_date - v_hire_date), 1))::int;

if v_dismissal_date > current_date then
                v_dismissal_date := current_date;
end if;
else
            v_dismissal_date := null;
end if;

insert
	into
	courier (
            courier_id,
	first_name,
	last_name,
	middle_name,
	phone_number,
	status,
	hire_date,
	dismissal_date,
	coefficient
        )
values (
            exts.uuid_generate_v4(),
            left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 100),
            left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 100),
            left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 100),
            '+7' || lpad(floor(random() * 10000000000)::bigint::text, 10, '0'),
            v_courier_status,
            v_hire_date,
            v_dismissal_date,
            (floor(random() * 5) + 1) * 0.1
        )
        returning courier_id
into
	v_id;

v_couriers := array_append(v_couriers, v_id);

if v_courier_status <> 'уволен'::courier_status then
            v_has_active := true;
end if;
end loop;

if not v_has_active then
        update
	courier
set
	status = 'свободен'::courier_status,
	dismissal_date = null
where
	courier_id = v_couriers[1];
end if;
-- ============================================================
-- 3. ADDRESS (value под рестораны + value*4 под клиентов)
-- ============================================================
    for i in 1.. value loop
        insert
	into
	address (address_id,
	street,
	house_number,
	apartment_office)
values (exts.uuid_generate_v4(),
                left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 100),
                left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 20),
                null)
        returning address_id
into
	v_id;

v_restaurant_addresses := array_append(v_restaurant_addresses, v_id);
end loop;

for i in 1..(value * 4) loop
        insert
	into
	address (address_id,
	street,
	house_number,
	apartment_office)
values (exts.uuid_generate_v4(),
                left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 100),
                left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 20),
                case
	when random() < 0.5 then null
	else left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 20)
end)
        returning address_id
into
	v_id;

v_client_addresses := array_append(v_client_addresses, v_id);
end loop;
-- ============================================================
-- 4. RESTAURANT
-- ============================================================
    for i in 1.. value loop
        v_work_start := make_time(8 + floor(random() * 4)::int, 0, 0);

v_work_end := make_time(18 + floor(random() * 5)::int, 0, 0);

insert
	into
	restaurant (
            restaurant_id,
	restaurant_name,
	address_id,
	description,
	work_start,
	work_end,
	inn,
	ogrn,
	settlement_account,
	rating,
	status
        )
values (
            exts.uuid_generate_v4(),
            left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 100),
            v_restaurant_addresses[i],
            coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'),
            v_work_start,
            v_work_end,
            lpad((floor(random() * 900000000000) + 100000000000)::bigint::text, 12, '0'),
            lpad((floor(random() * 900000000000000) + 100000000000000)::bigint::text, 15, '0'),
            lpad((floor(random() * 9000000000000000000) + 40000000000000000000)::numeric::text, 20, '0'),
            null,
            (enum_range(null::restaurant_status))[floor(random() * cardinality(enum_range(null::restaurant_status)))::int + 1]
        )
        returning restaurant_id
into
	v_id;

v_restaurants := array_append(v_restaurants, v_id);
end loop;
-- ============================================================
-- 5. CLIENT
-- ============================================================
    for i in 1.. value loop
        insert
	into
	client (client_id,
	login,
	password,
	phone_number)
values (exts.uuid_generate_v4(),
                left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 41) || '_' || left(exts.uuid_generate_v4()::text, 8),
                md5(random()::text),
                '+7' || lpad(floor(random() * 10000000000)::bigint::text, 10, '0'))
        returning client_id
into
	v_id;

v_clients := array_append(v_clients, v_id);
end loop;
-- ============================================================
-- 6. CLIENT_ADDRESS
-- ============================================================
    for i in 1.. value loop
        for j in 1..4 loop
            insert
	into
	client_address (client_id,
	address_id)
values (v_clients[i],
v_client_addresses[(i - 1) * 4 + j])
            on
conflict do nothing;
end loop;
end loop;
-- ============================================================
-- 7. PRODUCT
-- ============================================================
    for i in 1..(value * 5) loop
        v_idx := ((i - 1) % value) + 1;

insert
	into
	product (
            product_id,
	product_name,
	product_category_id,
	price,
	restaurant_id,
	photo_url,
	rating,
	status,
	description
        )
values (
            exts.uuid_generate_v4(),
            left(coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'), 150),
            v_categories[floor(random() * array_length(v_categories, 1))::int + 1],
            round((100 + random() * 1000)::numeric, 2),
            v_restaurants[v_idx],
            case
	when random() < 0.5 then null
	else 'https://foodexpress.ru/' || md5(random()::text) || '.jpg'
end,
            null,
            (enum_range(null::product_status))[floor(random() * cardinality(enum_range(null::product_status)))::int + 1],
            coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а')
        );
end loop;
-- ============================================================
-- 7a. КЭШ МЕНЮ
-- ============================================================
v_products_cache := '{}'::jsonb;

for v_id,
v_cached_item in
        select
	restaurant_id,
	jsonb_agg(jsonb_build_object('id', product_id, 'price', price) order by random())
from
	product
group by
	restaurant_id
    loop
        v_products_cache := v_products_cache || jsonb_build_object(v_id::text, v_cached_item);
end loop;
-- ============================================================
-- 8. ORDER and ORDER_STRUCTURE
-- ============================================================
    for i in 1..(value * 5) loop
    declare
        v_client_idx int := floor(random() * array_length(v_clients, 1))::int + 1;

v_courier_idx int := floor(random() * array_length(v_couriers, 1))::int + 1;

v_client uuid := v_clients[v_client_idx];

v_restaurant uuid := v_restaurants[floor(random() * array_length(v_restaurants, 1))::int + 1];

v_courier uuid := v_couriers[v_courier_idx];

v_c_hire date;

v_c_dism date;

v_days_limit int;

begin
        select
	hire_date,
	dismissal_date
into
	v_c_hire,
	v_c_dism
from
	courier
where
	courier_id = v_courier;

v_days_limit := greatest(coalesce(v_c_dism, current_date) - v_c_hire, 1);

v_order_ts := (v_c_hire + floor(random() * v_days_limit)::int)::timestamp
                    + make_interval(secs => floor(random() * 86400)::int);

v_address := v_client_addresses[(v_client_idx - 1) * 4 + floor(random() * 4)::int + 1];

v_selected_products := array[]::uuid[];

v_selected_quantities := array[]::numeric[];

v_selected_prices := array[]::numeric[];

v_product_count := floor(random() * jsonb_array_length(v_products_cache -> v_restaurant::text))::int + 1;

if v_product_count > 5 then v_product_count := 5;
end if;

for j in 1.. v_product_count loop
            v_cached_item := v_products_cache -> v_restaurant::text -> (j - 1);

v_selected_products := array_append(v_selected_products, (v_cached_item->>'id')::uuid);

v_price := (v_cached_item->>'price')::numeric;

v_selected_prices := array_append(v_selected_prices, v_price);
-- Генерация количества
v_selected_quantities := array_append(
                v_selected_quantities,
                case
                    when random() < 0.5
                        then floor(random() * 10 + 1)::numeric
                    else round((0.1 + random() * 10.9)::numeric, 3)
                end
            );
end loop;

v_order_amount := 0;

for j in 1.. array_length(v_selected_products, 1) loop
            v_order_amount := v_order_amount + v_selected_quantities[j] * v_selected_prices[j];
end loop;

v_order_amount := round(v_order_amount, 2);

if v_order_amount < 1000 then
            v_factor := ceil(1000 / v_order_amount) + 1;

for j in 1.. array_length(v_selected_quantities, 1) loop
-- Защита от переполнения numeric(6,3), о которой мы говорили (максимум 500)
v_selected_quantities[j] := least(v_selected_quantities[j] * v_factor, 500);
end loop;

v_order_amount := 0;

for j in 1.. array_length(v_selected_products, 1) loop
                v_order_amount := v_order_amount + v_selected_quantities[j] * v_selected_prices[j];
end loop;

v_order_amount := round(v_order_amount, 2);
end if;

v_commission := round(v_order_amount * 0.10, 2);

v_total := v_order_amount + v_commission;

v_order_status := (enum_range(null::order_status))[floor(random() * cardinality(enum_range(null::order_status)))::int + 1];

if v_order_status = 'доставлен'::order_status then
            v_delivery_ts := v_order_ts + make_interval(hours => (1 + floor(random() * 5)::int));
else
            v_delivery_ts := null;
end if;

v_id := exts.uuid_generate_v4();

insert
	into
	"order" (
            order_id,
	courier_id,
	client_id,
	address_id,
	restaurant_id,
	order_timestamp,
	delivery_timestamp,
	order_amount,
	commission,
	total_amount,
	status,
	pay_status,
	description
        )
values (
            v_id,
v_courier,
v_client,
v_address,
v_restaurant,
            v_order_ts,
v_delivery_ts,
v_order_amount,
v_commission,
            v_total,
v_order_status,
'ожидает'::pay_status,
            coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а')
        );

for j in 1.. array_length(v_selected_products, 1) loop
            insert
	into
	order_structure (order_id,
	product_id,
	restaurant_id,
	quantity)
values (v_id,
v_selected_products[j],
v_restaurant,
v_selected_quantities[j]);
end loop;

v_orders := array_append(v_orders, v_id);

v_order_restaurants := array_append(v_order_restaurants, v_restaurant);

v_order_clients := array_append(v_order_clients, v_client);

v_order_totals := array_append(v_order_totals, v_total);
end;
end loop;
-- ============================================================
-- 9. PAYMENT
-- ============================================================
    for i in 1..(value * 5) loop
        select
	status
into
	v_order_status
from
	"order"
where
	order_id = v_orders[i];

if v_order_status = 'доставлен'::order_status then
            v_attempts := 1;

v_success_idx := 1;

elsif v_order_status = 'отменён'::order_status then
            v_attempts := 1 + floor(random() * 2)::int;

v_success_idx := 0;
else
            v_attempts := 1 + floor(random() * 2)::int;

v_success_idx := case
	when random() < 0.7 then 1
	else 0
end;
end if;

for j in 1.. v_attempts loop
            if j = v_success_idx then
                v_payment_status := 'успех'::payment_status;
else
                v_payment_status := case
	when random() < 0.5 then 'ошибка'::payment_status
	else 'в_обработке'::payment_status
end;
end if;

insert
	into
	payment (
                payment_id,
	order_id,
	payment_type,
	amount,
	transaction_id,
	transaction_timestamp,
	status
            )
values (
                exts.uuid_generate_v4(),
                v_orders[i],
                (enum_range(null::payment_type))[floor(random() * cardinality(enum_range(null::payment_type)))::int + 1],
                v_order_totals[i],
                md5(random()::text),
                v_now,
                v_payment_status
            );
end loop;

select
	case
		when exists (
		select
			1
		from
			payment
		where
			order_id = v_orders[i]
			and status = 'успех') then 'оплачен'::pay_status
		when exists (
		select
			1
		from
			payment
		where
			order_id = v_orders[i]
			and status = 'в_обработке') then 'ожидает'::pay_status
		else 'ошибка'::pay_status
	end
into
	v_order_pay_status;

update
	"order"
set
	pay_status = v_order_pay_status
where
	order_id = v_orders[i];
end loop;
-- ============================================================
-- 10. REVIEW
-- ============================================================
    for i in 1..(value * 5) loop
        v_review_type := (enum_range(null::review_entity_type))[floor(random() * cardinality(enum_range(null::review_entity_type)))::int + 1];

case
	v_review_type
            when 'блюдо'::review_entity_type then
                select
	product_id
into
	v_review_entity
from
	order_structure
where
	order_id = v_orders[i]
limit 1;
when 'ресторан'::review_entity_type then
                v_review_entity := v_order_restaurants[i];
when 'заказ'::review_entity_type then
                v_review_entity := v_orders[i];
end case;

if v_review_entity is not null then
            insert
	into
	review (
                review_id,
	client_id,
	review_timestamp,
	entity_id,
	entity_type,
	order_id,
	description,
	photo_url,
	rating
            )
values (
                exts.uuid_generate_v4(),
                v_order_clients[i],
                v_now - make_interval(days => floor(random() * 180)::int),
                v_review_entity,
                v_review_type,
                v_orders[i],
                coalesce(nullif(repeat(substring('абвгдеёжзийклмнопрстуфхцчшщъыьэюя', 1, floor(random() * 33 + 1)::int), floor(random() * 3 + 1)::int), ''), 'а'),
                case
	when random() < 0.5 then null
	else 'foodexpress.ru/' || md5(random()::text) || '.jpg'
end,
                floor(random() * 5)::int + 1
            );
end if;
end loop;
-- ============================================================
-- 11. COURIER_PAY
-- ============================================================
    for v_month_start in
        select
	generate_series(
            date_trunc('month', current_date - interval '5 months')::date,
            date_trunc('month', current_date)::date,
            interval '1 month'
        )::date
    loop
        for i in 1.. array_length(v_couriers, 1) loop
            select
	count(*),
	coalesce(sum(o.commission), 0)
              into
	v_delivery_count,
	v_sum_commission
from
	"order" o
where
	o.courier_id = v_couriers[i]
	and o.status = 'доставлен'::order_status
	and date_trunc('month', o.order_timestamp)::date = v_month_start;

select
	coefficient
into
	v_cur_coefficient
from
	courier
where
	courier_id = v_couriers[i];

v_pay_amount := round(v_cur_coefficient * v_sum_commission, 2);

insert
	into
	courier_pay (year,
	month,
	courier_id,
	amount,
	coefficient_used)
values (
                extract(year from v_month_start)::int,
                extract(month from v_month_start)::int,
                v_couriers[i],
                v_pay_amount,
                v_cur_coefficient
            )
            on
conflict (year,
month,
courier_id) do
update
set
	amount = excluded.amount,
	coefficient_used = excluded.coefficient_used;

if v_delivery_count <= 150 then v_new_coefficient := 0.1;

elsif v_delivery_count <= 250 then v_new_coefficient := 0.2;

elsif v_delivery_count <= 500 then v_new_coefficient := 0.3;
else v_new_coefficient := 0.5;
end if;

update
	courier
set
	coefficient = v_new_coefficient
where
	courier_id = v_couriers[i]
	and status <> 'уволен'::courier_status;
end loop;
end loop;
end;

$$;
