create or replace
procedure erase_test_data()
language plpgsql as $$
begin
    truncate
	table review,
	payment,
	order_structure,
	"order",
	product,
	restaurant,
	client_address,
	client,
	courier_pay,
	courier,
	product_category,
	address cascade;
end;

$$;
