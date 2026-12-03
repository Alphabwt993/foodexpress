create or replace
function rating_change() returns trigger as $$
begin
-- пересчитываем product.rating для всех затронутых блюд
    update
	product p
set
	rating = (
	select
		round(avg(r.rating), 2)
	from
		review r
	where
		r.entity_type = 'блюдо'
		and r.entity_id = p.product_id
    )
where
	p.product_id in (
	select
		old.entity_id
	where
		tg_op in ('update', 'delete')
			and old.entity_type = 'блюдо'
	union
		select
			new.entity_id
		where
			tg_op in ('insert', 'update')
				and new.entity_type = 'блюдо'
    );
-- пересчитываем restaurant.rating для всех затронутых ресторанов
    update
	restaurant rst
set
	rating = (
	select
		round(avg(r.rating), 2)
	from
		review r
	where
		r.entity_type = 'ресторан'
		and r.entity_id = rst.restaurant_id
    )
where
	rst.restaurant_id in (
	select
		old.entity_id
	where
		tg_op in ('update', 'delete')
			and old.entity_type = 'ресторан'
	union
		select
			new.entity_id
		where
			tg_op in ('insert', 'update')
				and new.entity_type = 'ресторан'
    );

return coalesce(new, old);
end;

$$ language plpgsql;
-- удаляем старый триггер, если он существует (чтобы не было конфликтов при повторном запуске)
drop trigger if exists trg_rating_change on
review;
-- создаем триггер заново
create trigger trg_rating_change
after
insert
	or
update
	or
delete
	on
	review
for each row execute function rating_change();
