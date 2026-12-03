# Обоснование ограничений

## Enum-типы



| Тип | Значения | BR |
|---|---|---|
| restaurant_status | 'активен', 'неактивен' | BR-4.3 |
| product_status | 'доступно', 'нет_в_наличии', 'архив' | BR-5.5 |
| courier_status | 'свободен', 'занят', 'на_доставке', 'уволен' | BR-6.2 |
| order_status | 'создан', 'готовится', 'в_доставке', 'доставлен', 'отменён' | BR-7.7 |
| pay_status | 'ожидает', 'оплачен', 'ошибка' | BR-7.9 |
| payment_type | 'карта', 'наличные', 'безнал' | BR-8.2 |
| payment_status | 'успех', 'ошибка', 'в_обработке' | BR-8.2 |
| review_entity_type | 'блюдо', 'ресторан', 'заказ' | BR-9.1 |
---

## Ловушки

### Ловушка 1: `payment` — неполная сущность

**Какие атрибуты добавил в `payment` и почему** (BR-8.2):

```
Добавил: payment_type (enum), amount (numeric), transaction_id (varchar), transaction_timestamp (timestamp), status (enum).

Обоснование: BR-8.2 требует, чтобы каждая попытка оплаты имела тип, сумму, идентификатор транзакции, дату/время и статус. Без этих атрибутов сущность payment не сможет отразить попытку оплаты.
```

**Где хранится тип оплаты — `payment` или `order`** (BR-8.6):

```
payment

Обоснование: BR-8.6 явно указывает, что тип оплаты относится к попытке, а не к заказу. У заказа может быть несколько попыток с разными типами (например, клиент сначала пытался оплатить картой, потом наличными).
```

### Ловушка 2: `order.address_id` — принадлежность клиенту (BR-7.4)

**Как обеспечено, что адрес доставки принадлежит клиенту:**

```
Составной FK на client_address(client_id, address_id).

В таблице order добавлено:
FOREIGN KEY (client_id, address_id) REFERENCES client_addres (client_id, address_id)

Это гарантирует, что пара (client_id, address_id) существует в client_address, т.е. адрес принадлежит именно этому клиенту. 

Решение на уровне БД, не требует триггеров.
```

### Ловушка 3: `order_structure` — один ресторан в заказе (BR-7.3)

**Как обеспечено, что все блюда из `order.restaurant_id`:**

```
Составные FK:
1) FOREIGN KEY (order_id, restaurant_id) REFERENCES "order"(order_id, restaurant_id)
2) FOREIGN KEY (product_id, restaurant_id) REFERENCES product(product_id, restaurant_id)

Для этого в order добавлен UNIQUE (order_id, restaurant_id), 
в product — UNIQUE (product_id, restaurant_id).

Логика: order_structure.restaurant_id одновременно ссылается на ресторан заказа и на ресторан блюда. Если блюдо из другого ресторана, FK не пропустит вставку.
```

### Ловушка 4: `review` — полиморфизм (BR-9.1)

**Как реализована валидность `review.entity_id`:**

```
Гибрид: полиморфизм (entity_type + entity_id) + триггер validate_review.

Обоснование выбора:
- Чистая нормализация (три отдельные таблицы review_product/review_restaurant/review_order) усложнила бы запросы и не требуется бизнесом.
- Полиморфизм без проверки позволил бы ссылаться на несуществующие объекты.
- Триггер validate_review проверяет:
  для 'блюдо' — что entity_id есть в order_structure этого order_id;
  для 'ресторан' — что entity_id = order.restaurant_id;
  для 'заказ' — что entity_id = order_id.

Также триггер проверяет, что review.client_id совпадает с order.client_id (BR-9.2).
```

---

## CHECK-ограничения



| Таблица | Столбец | Условие | BR | Обоснование |
|---|---|---|---|---|
| client | password | password ~ '^[a-f0-9]{32}$' | BR-2.3 | Пароль хранится как MD5 — 32 hex-символа. |
| restaurant | work_end | work_end > work_start | BR-4.4 | Время закрытия позже времени открытия. |
| restaurant | rating | rating >= 0 AND rating <= 5 | BR-4.2 | Рейтинг от 0 до 5. |
| courier | dismissal_date | dismissal_date >= hire_date | BR-6.3 | Дата увольнения не раньше найма. |
| courier | coefficient | coefficient >= 0.1 AND coefficient <= 0.5 | BR-6.4 | Коэффициент от 0.1 до 0.5. |
| courier | status, dismissal_date | status != 'уволен' OR dismissal_date IS NOT NULL | BR-6.3 | Уволенный обязан иметь дату увольнения. |
| courier_pay | month | month BETWEEN 1 AND 12 | BR-10.2 | Месяц — от 1 до 12. |
| courier_pay | amount | amount >= 0 | BR-10.4 | Сумма зарплаты неотрицательна. |
| courier_pay | coefficient_used | coefficient_used >= 0.1 AND coefficient_used <= 0.5 | BR-6.4 | Применённый коэффициент в допустимом диапазоне. |
| product | price | price >= 0 | BR-5.3 | Цена неотрицательна. |
| product | rating | rating >= 0 AND rating <= 5 | BR-5.4 | Рейтинг от 0 до 5. |
| order | delivery_timestamp | delivery_timestamp >= order_timestamp | BR-7.13 | Время окончания доставки не раньше создания. |
| order | order_amount | order_amount >= 0 | — | Стоимость блюд неотрицательна (следствие BR-5.3). |
| order | commission | commission >= 0 | — | Комиссия неотрицательна (следствие BR-1.4). |
| order | total_amount | total_amount >= 1000 | BR-1.8, BR-7.11 | Минимальная сумма заказа 1000 ₽. |
| order | commission | commission = round(order_amount * 0.10, 2) | BR-1.4 | Комиссия — фиксированные 10% от суммы блюд. |
| order | total_amount | total_amount = order_amount + commission | BR-7.10 | Общая сумма = сумма блюд + комиссия. |
| payment | amount | amount >= 0 | — | Сумма платежа неотрицательна. |
| order_structure | quantity | quantity > 0 | BR-7.15 | Количество положительное. |
| review | rating | rating >= 1 AND rating <= 5 | BR-9.4 | Рейтинг отзыва от 1 до 5. |

---

## UNIQUE-ограничения

| Таблица | Столбцы | BR | Обоснование |
|---|---|---|---|
| client | login | BR-2.2 | Логин уникален. |
| client | phone_number | BR-2.2 | Телефон уникален. |
| client_address | (client_id, address_id) (PK) | BR-2.5 | Один адрес нельзя привязать к клиенту дважды. |
| restaurant | address_id | BR-3.3 | Два ресторана не могут делить адрес. |
| product_category | product_category_name | — | Название категории — естественный ключ справочника. |
| product | (product_id, restaurant_id) | BR-7.3 | Технический UNIQUE для составного FK в order_structure. |
| order | (order_id, restaurant_id) | BR-7.3 | Технический UNIQUE для составного FK в order_structure. |
| order | (order_id, client_id) | BR-7.4 | Технический UNIQUE для составного FK в order_structure/review. |
| order_structure | (order_id, product_id) (PK) | BR-7.16 | Одно блюдо не может встречаться в заказе дважды. |
| payment | transaction_id | BR-8.3 | Идентификатор транзакции уникален. |
| payment | (order_id) WHERE status = 'успех' (частичный) | BR-8.1 | Ровно одна успешная попытка на заказ. |
| review | (order_id, entity_type, entity_id) | BR-9.5 | В рамках заказа — не более одного отзыва на объект. |
| courier_pay | (year, month, courier_id) (PK) | BR-10.3 | Одна запись на курьера в месяц. |

Если UNIQUE частичный (с `WHERE`) — укажи условие в столбце «Столбцы» или отдельной строкой.

---

## FK-ограничения
| Таблица | Столбцы | → Таблица | BR | Обоснование |
|---|---|---|---|---|
| client_address | client_id | client(client_id) | BR-2.4 | Адрес привязан к существующему клиенту. |
| client_address | address_id | address(address_id) | BR-2.4 | Привязка к существующему адресу. |
| restaurant | address_id | address(address_id) | BR-3.3 | У ресторана ровно один адрес. |
| product | product_category_id | product_category(product_category_id) | BR-5.1 | Блюдо принадлежит категории. |
| product | restaurant_id | restaurant(restaurant_id) | BR-5.1 | Блюдо принадлежит ресторану. |
| courier_pay | courier_id | courier(courier_id) | BR-10.2 | Выплата привязана к курьеру. |
| order | courier_id | courier(courier_id) | BR-7.5 | Доставку выполняет курьер. |
| order | client_id | client(client_id) | BR-7.2 | Заказ привязан к клиенту. |
| order | restaurant_id | restaurant(restaurant_id) | BR-7.2 | Заказ привязан к ресторану. |
| order | (client_id, address_id) | client_address(client_id, address_id) | BR-7.4 | Адрес доставки принадлежит клиенту. |
| payment | order_id | order(order_id) | BR-8.1 | Платёж относится к заказу. |
| order_structure | (order_id, restaurant_id) | order(order_id, restaurant_id) | BR-7.3 | Позиция относится к заказу того же ресторана. |
| order_structure | (product_id, restaurant_id) | product(product_id, restaurant_id) | BR-7.3 | Блюдо — из того же ресторана. |
| review | client_id | client(client_id) | BR-9.2 | Отзыв оставлен клиентом. |
| review | (order_id, client_id) | order(order_id, client_id) | BR-9.2 | Отзыв — по заказу этого клиента. |


---

## NOT NULL (только бизнес-обязательные)

Сюда — **только** те `NOT NULL`, которые нельзя объяснить очевидностью.

**Не дублируй:**
- PK (всегда NOT NULL по определению);
- FK на NOT NULL поле (очевидно, если родитель NOT NULL);
- поля из BR с явным «обязательно» — только если хочешь подчеркнуть, что это не случайность.

| Таблица | Столбец | BR | Обоснование |
|---|---|---|---|
| client | login | BR-2.1 | Регистрация по логину. |
| client | password | BR-2.1 | Регистрация по паролю. |
| client | phone_number | BR-2.1 | Регистрация по телефону. |
| address | street, house_number | BR-3.1 | Адрес описывается улицей и домом. |
| restaurant | restaurant_name, description, work_start, work_end, inn, ogrn, settlement_account, status | BR-4.1, BR-4.5 | Название, описание, график, реквизиты, статус обязательны. |
| courier | last_name, first_name, phone_number, status, hire_date, coefficient | BR-6.1 | ФИО, телефон, статус, дата найма, коэффициент обязательны. |
| product | product_name, price, restaurant_id, product_category_id, status, description | BR-5.2 | Название, цена, ресторан, категория, статус, описание обязательны. |
| order | client_id, restaurant_id, courier_id, address_id, order_timestamp, order_amount, commission, total_amount, status, pay_status | BR-7.1, BR-7.2, BR-7.5, BR-7.4 | Все ключевые атрибуты заказа обязательны. |
| payment | order_id, payment_type, amount, transaction_id, transaction_timestamp, status | BR-8.2 | Все атрибуты попытки оплаты обязательны. |
| order_structure | order_id, product_id, restaurant_id, quantity | BR-7.14 | Позиция заказа обязательна. |
| review | client_id, review_timestamp, entity_id, entity_type, order_id, description, rating | BR-9.3 | Текст, рейтинг, дата, привязка к заказу/клиенту/объекту обязательны. |
| courier_pay | year, month, courier_id, amount, coefficient_used | BR-10.2 | Все атрибуты выплаты обязательны. |

---

## NULL (осознанно разрешено)

| Таблица | Столбец | BR | Почему NULL |
|---|---|---|---|
| address | apartment_office | BR-3.2 | Квартира/офис необязательна. |
| product | photo_url | BR-5.6 | Фотография необязательна. |
| product | rating | BR-9.7 | Если отзывов нет — рейтинг NULL. |
| restaurant | rating | BR-9.7 | Если отзывов нет — рейтинг NULL. |
| courier | dismissal_date | BR-6.3 | У работающего курьера даты увольнения нет. |
| order | delivery_timestamp | BR-7.12 | Заполняется при статусе 'доставлен'. |
| order | description | — | Комментарий к заказу необязателен (в BR не требуется). |
| review | photo_url | BR-9.3 | Фотография в отзыве необязательна. |

---

## DEFAULT и GENERATED

| Таблица | Столбец | Что | Обоснование |
|---|---|---|---|
| все таблицы | *_id | DEFAULT exts.uuid_generate_v4() | BR-11.1 — все ID генерируются на сервере. |
| courier | coefficient | DEFAULT 0.1 | BR-6.5 — изначальный коэффициент нового курьера. |
| order | order_timestamp | DEFAULT localtimestamp | BR-11.2 — время создания фиксируется при вставке. |
| payment | transaction_timestamp | DEFAULT localtimestamp | BR-11.2 — время транзакции фиксируется. |
| review | review_timestamp | DEFAULT localtimestamp | BR-11.2 — время отзыва фиксируется. |

Если `commission` и/или `total_amount` — `GENERATED ALWAYS AS` — обоснуй здесь. Если обычные поля с `CHECK` — тоже обоснуй выбор.

---

## Нормализация (3НФ)


```
Все таблицы в 3НФ:
- 1НФ: все атрибуты атомарны (UUID, числа, строки, enum). 
  Многозначных атрибутов нет — связи M:N вынесены (client_address, order_structure).
- 2НФ: все неключевые атрибуты зависят от полного PK. 
  Составные PK (client_address, order_structure, courier_pay) — неключевые 
  атрибуты зависят от всей пары/тройки, а не от части.
- 3НФ: транзитивных зависимостей нет. 
  * order.commission зависит от order_amount (BR-1.4) — это вычисляемое поле. 
    Оставили его как хранимое, чтобы не пересчитывать при каждом чтении 
    (BR-7.10 требует явно хранить три суммы). CHECK гарантирует консистентность.
  * order.total_amount зависит от order_amount + commission — аналогично.
  * product.rating и restaurant.rating — агрегаты, поддерживаются триггером 
    rating_change (BR-9.6). Это осознанная денормализация для скорости чтения: без неё каждый запрос «рейтинг ресторана» требовал бы AVG по review.
  * review.entity_type + entity_id — полиморфизм. Разделение таблицы на 3 таблицы: review_product, review_ restaurant, review_ order приведет к усложнению запросов, избыточности (много join-ов) и нарушит принцип единого реестра отзывов. Не нарушает 3НФ: это не транзитивная зависимость, а дискриминатор типа. Валидность обеспечивается триггером (см. ловушку 4).


```



