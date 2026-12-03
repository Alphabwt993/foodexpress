create or replace
procedure add_product(
    p_restaurant_id uuid,
    p_product_category_id uuid,
    p_name varchar,
    p_price numeric,
    p_rating numeric,
    p_status product_status,
    p_description text,
    p_photo_url text default null
)
language plpgsql as $$
begin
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
p_name,
p_product_category_id,
p_price,
p_restaurant_id,
p_photo_url,
p_rating,
p_status,
p_description
    );
end;

$$;
-- Никаких ручных проверок IF NOT EXISTS — полагаемся на FK и CHECK ограничения.
-- product_id не принимаем, генерируем внутри.Теперь процедура выполняет одну
-- задачу — вставку данных. Вся валидация данных (существует ли ресторан) 
-- на уровне ограничений целостности. Ошибка от БД будет содержать имя ограничения,
-- бэкенд её перехватит и выдаст пользователю нужное сообщение.
