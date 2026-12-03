create or replace
function get_statistic()
returns table (
    restaurant_name varchar,
    best_product_name varchar,
    total_amount numeric,
    avg_amount numeric,
    best_user varchar
)
language plpgsql as $$
begin
    return query
 with order_stats as (
select
	o.restaurant_id,
	sum(o.total_amount) as total_amount,
	round(avg(o.total_amount), 2) as avg_amount
from
	"order" o
where
	o.status = 'доставлен'
group by
	o.restaurant_id
    ),    
    product_sales as (
select
	o.restaurant_id,
	p.product_name,
	sum(os.quantity) as total_quantity
from
	"order" o
join order_structure os on
	o.order_id = os.order_id
join product p on
	os.product_id = p.product_id
where
	o.status = 'доставлен'
group by
	o.restaurant_id,
	p.product_id,
	p.product_name
    ),
    best_product as (
select
	distinct on
	(restaurant_id) restaurant_id,
	product_name
from
	product_sales
order by
	restaurant_id,
	total_quantity desc
    ),
    client_orders as (
select
	o.restaurant_id,
	c.login,
	count(*) as order_count
from
	"order" o
join client c on
	o.client_id = c.client_id
where
	o.status = 'доставлен'
group by
	o.restaurant_id,
	c.client_id,
	c.login
    ),
    best_client as (
select
	distinct on
	(restaurant_id) restaurant_id,
	login
from
	client_orders
order by
	restaurant_id,
	order_count desc
    )
    select
	r.restaurant_name,
	bp.product_name,
	os.total_amount,
	os.avg_amount,
	bc.login
from
	restaurant r
left join order_stats os on
	r.restaurant_id = os.restaurant_id
left join best_product bp on
	r.restaurant_id = bp.restaurant_id
left join best_client bc on
	r.restaurant_id = bc.restaurant_id;
end;

$$;
