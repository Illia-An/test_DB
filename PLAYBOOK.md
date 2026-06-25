Методичка: песочница SQL Server → перенос в test_02
Используйте как чеклист для себя и как промпты для агента.
Каждый шаг: цель → что сказать агенту → как проверить → критерий «можно дальше».

Общие правила для агента (вставлять в начало любого шага)
Контекст: проект test_DB — песочница для Stage 1 (MULTI_METRIC_PLANNING_SPEC).
Цель: SQL Server + SSMS + store_metric_monthly.sql + pyodbc + DataFrame 8 колонок.
Не трогать: Streamlit, planner, export, pytest suite test_02.
Правила: uv run, .env не в git, минимальный diff, логика SQL = копия из test_02/sql/store_metric_monthly.sql.
После изменений — запусти команду и покажи вывод.

---

## Read-only policy

**Принцип:** исходные таблицы на SQL Server (`McWeb_Survey`, `tbl_Complaint`, `tbl_TRHE_Transaction`) — **только для чтения**. Все эксперименты, заметки и артефакты — **только внутри `test_DB`** (файлы `.sql`, `.env`, Python, `NOTES.md`).

### Что не меняет исходные данные

| Действие | Меняет данные на сервере? |
|----------|---------------------------|
| Открыть / сохранить `SQLQuery12.sql` (или другой `.sql`) на диске | Нет — меняется только файл |
| Выполнить **SELECT** / **WITH** … **SELECT** | Нет |
| `DECLARE @var` (локальные переменные сессии) | Нет |
| `pandas.read_sql(SELECT …)` из Python | Нет |
| Записать результат в `NOTES.md`, CSV, DataFrame локально | Нет |

### Что меняет данные (запрещено на исходнике)

| Команда | Риск |
|---------|------|
| `INSERT`, `UPDATE`, `DELETE`, `MERGE` | Изменение строк в таблицах |
| `TRUNCATE TABLE` | Очистка таблицы |
| `CREATE`, `DROP`, `ALTER` | Изменение структуры БД |
| `02_seed_data.sql`, `01_create_tables.sql` | Только на **отдельной** песочной БД (`StoreMetricsSandbox`), **не** на корпоративных таблицах |

### Два режима работы

| Режим | База | Разрешённые скрипты |
|-------|------|---------------------|
| **A — чтение исходника** (основной) | Ваша БД из SSMS, реальные 3 таблицы | Только `SELECT` / CTE (`store_metric_monthly.sql`, `SQLQuery12.sql`) |
| **B — синтетическая песочница** (опционально) | `StoreMetricsSandbox` | `01_create_tables.sql`, `02_seed_data.sql` — **только** если БД создана для обучения |

**По умолчанию используйте режим A.** Режим B — только на изолированной БД, не на prod/dev с живыми данными.

### Где живут изменения

```
SQL Server (исходник)     →  только чтение (SELECT)
test_DB/                  →  копии SQL, .env, Python, NOTES.md, вывод
test_02/                  →  не трогать из песочницы до финального переноса
```

### Промпт агенту (read-only)

```
Режим read-only: на SQL Server выполняем только SELECT.
Не создавай и не запускай INSERT/UPDATE/DELETE/DDL на исходных таблицах.
Seed и DDL — только для отдельной БД StoreMetricsSandbox, если я явно попрошу режим B.
Все артефакты — только в test_DB.
```

---

## Чеклист перед Execute (F5) в SSMS

Выполняйте **перед каждым** запуском запроса в SSMS (включая `SQLQuery12.sql`).

### 1. Подключение и база

- [ ] В статус-баре SSMS — **правильный server** (тот же, что в `.env`)
- [ ] В dropdown базы выбрана **нужная database** (не `master`, если работаете с метриками)
- [ ] Понимаю: это **исходник (режим A)** или **изолированная песочница (режим B)**

### 2. Текст запроса

- [ ] В окне запроса **нет** `INSERT`, `UPDATE`, `DELETE`, `MERGE`, `TRUNCATE`
- [ ] **Нет** `CREATE`, `DROP`, `ALTER` (если не режим B на `StoreMetricsSandbox`)
- [ ] Запрос — **SELECT** или CTE с финальным **SELECT** (`store_metric_monthly.sql` — OK)
- [ ] Нет случайного выделения фрагмента с DML (Execute выполняет только выделенное)

### 3. Быстрая проверка (Ctrl+F в окне запроса)

Искать (регистронезависимо). Если найдено — **стоп**, не жать F5:

```
INSERT  UPDATE  DELETE  MERGE  TRUNCATE  DROP TABLE  CREATE TABLE  ALTER TABLE
```

### 4. Опционально: план выполнения

- [ ] Query → **Display Estimated Execution Plan**
- [ ] В плане нет операторов **Insert**, **Update**, **Delete**, **Create** — только **Select**, **Compute**, **Aggregate**, **Join**

### 5. После Execute

- [ ] Результат — набор строк (Results), не сообщение «N rows affected» от DML
- [ ] Если нужно сохранить — только в `test_DB` (`NOTES.md`, экспорт CSV), не обратно в исходные таблицы

### Стоп-сигналы (немедленно отменить / не повторять)

| Симптом | Действие |
|---------|----------|
| Сообщение «(N row(s) affected)» после INSERT/UPDATE/DELETE | Проверить, что запущено; на исходнике — эскалация DBA |
| «Cannot drop table …» / «Table already exists» | Вы в режиме DDL — переключиться на режим A или другую БД |
| Сомнение в тексте запроса | Выполнить только `SELECT TOP 10 * FROM …` для одной таблицы |

---

Фаза 0 — Подготовка окружения
Шаг 0.1 — Выбор SQL Server
Ваш выбор	Промпт агенту
Docker
«Настрой docker-compose для SQL Server (mcr.microsoft.com/mssql/server), БД StoreMetricsSandbox, sa-пароль в .env»
LocalDB
«Документируй connection string для (localdb)\MSSQLLocalDB, БД StoreMetricsSandbox»
Express
«Документируй подключение к localhost\SQLEXPRESS»
Вы проверяете:


 SSMS подключается к серверу

 Видна (или создаётся) БД StoreMetricsSandbox

 В Windows есть ODBC Driver 17/18 for SQL Server
Стоп, если: SSMS не коннектится — Python бессмысленен.

Шаг 0.2 — Структура проекта
Промпт агенту:

В test_DB создай структуру sql-sandbox:
- pyproject.toml: uv add pandas pyodbc
- .env.example, .env (в .gitignore)
- sql/01_create_tables.sql, sql/02_seed_data.sql, sql/store_metric_monthly.sql (копия из test_02)
- scripts/fetch_metrics.py
- NOTES.md (пустой шаблон)
Удали или не используй SQLite main.py для этого задания.
Вы проверяете:


 uv sync без ошибок

 store_metric_monthly.sql идентичен test_02/sql/store_metric_monthly.sql

 .env не в git (git status не показывает .env)
Критерий перехода: структура на диске есть, зависимости установлены.

Фаза 1 — Навык 1: подключение к SQL Server (SSMS)
Шаг 1.1 — DDL: три таблицы
Промпт агенту:

Напиши sql/01_create_tables.sql с таблицами McWeb_Survey, tbl_Complaint, tbl_TRHE_Transaction.
Имена и колонки — как в test_02/db_schema.md. Добавь IF NOT EXISTS / DROP IF EXISTS для идемпотентности.
Вы в SSMS:

New Query → выбрать StoreMetricsSandbox
Выполнить 01_create_tables.sql
Вы проверяете:


 Три таблицы в Object Explorer

 Колонки: PrintStore, StoreIndex, StoreID, PrintDate, ComplaintDate, sale_Date, и т.д.
Критерий: SELECT TOP 1 * FROM McWeb_Survey — пусто, без ошибки.

Шаг 1.2 — Connection string в NOTES.md
Промпт агенту:

Заполни NOTES.md: сервер, БД, драйвер ODBC, пример .env (без реального пароля в git).
Вы проверяете:


 Можете подключиться в SSMS с теми же параметрами, что в .env
Фаза 2 — Навык 2: 3 таблицы → 1 analytical query
Шаг 2.1 — Seed с заранее известной «золотой» строкой
Промпт агенту:

Напиши sql/02_seed_data.sql:
- Минимум StoreID=1, октябрь 2024
- Данные для survey, complaints, transactions
- В NOTES.md добавь таблицу EXPECTED для Store 1 / 2024 / 10:
  5Percent, SurveyVolume, TTS, CustIssueDelivery, CustIssueCounter
- Цифры посчитай вручную по формулам из db_schema.md ДО написания SQL-агрегации.
Формулы для вашей сверки (считайте сами, не доверяйте агенту вслепую):

Метрика	Расчёт
5Percent
100 × (ответы с Answer_Value=5) / (все ответы) при Question_ID=1
SurveyVolume
число строк survey за месяц
TTS
AVG(TRHE_StoredTime)
CustIssueDelivery
1000 × delivery_complaints / delivery_txn_sum
CustIssueCounter
1000 × counter_complaints / counter_txn_sum
Правила из SQL:

delivery txn: TRHE_SalesType IN (2, 3)
delivery complaint: ComplaintType LIKE '%Delivery%'
denominator = 0 → NULL, не 0
Вы в SSMS: выполнить 02_seed_data.sql

Вы проверяете:


 SELECT COUNT(*) FROM McWeb_Survey WHERE PrintStore=1 — ожидаемое число

 В NOTES.md записаны ваши ожидаемые значения до запуска полного запроса
Критерий: seed воспроизводим (можно пересоздать БД и снова выполнить 01+02).

Шаг 2.2 — Отладка SQL по CTE (в SSMS)
Промпт агенту (если SQL не сходится):

store_metric_monthly.sql не даёт ожидаемую строку Store 1/2024/10.
Разбей отладку: отдельные SELECT из survey_monthly, complaint_monthly, txn_monthly.
Покажи промежуточные значения и сравни с NOTES.md.
Вы в SSMS — выполняйте по очереди:

-- 1) только survey_monthly
-- 2) только complaint_monthly  
-- 3) только txn_monthly
-- 4) joined без финального SELECT
-- 5) полный store_metric_monthly.sql
Чеклист сверки для Store 1 / 2024 / 10:

Проверка	Ожидание
survey_monthly
5Percent, SurveyVolume = NOTES
complaint_monthly
DeliveryComplaints, CounterComplaints
txn_monthly
TTS, DeliveryTxnCount, CounterTxnCount
финальный SELECT
все 8 колонок = NOTES
Критерий перехода: одна строка в SSMS точно совпадает с NOTES.md (допустимо ±0.01 на float).

Стоп, если: расхождение в survey — проверьте Question_ID=1 и Answer_Value=5.

Фаза 3 — Навык 3: тот же SQL из Python (pyodbc)
Шаг 3.1 — Скрипт fetch_metrics.py
Промпт агенту:

Создай scripts/fetch_metrics.py (~30–50 строк):
- читает .env (DB_DRIVER, DB_SERVER, DB_DATABASE, DB_UID, DB_PWD)
- pyodbc.connect + pandas.read_sql(store_metric_monthly.sql)
- печатает df.shape и строку StoreID=1, Year=2024, Month=10
- проверяет 8 колонок: StoreID, Year, Month, 5Percent, SurveyVolume, TTS, CustIssueDelivery, CustIssueCounter
Вы запускаете:

cd "C:\McDonalds\01_SOURCES(clean_code)\test_DB"
uv run python scripts/fetch_metrics.py
Вы проверяете:


 Нет ошибки подключения

 df.shape[1] == 8

 Строка Store 1/2024/10 = SSMS = NOTES.md
Критерий: Python и SSMS дают одну и ту же golden row.

Шаг 3.2 — Ошибки подключения (намеренно)
Промпт агенту:

Добавь в NOTES.md раздел «Типичные ошибки»: неверный пароль, неверный server, неверный driver.
Покажи текст исключения pyodbc для каждого случая.
Вы проверяете (вручную, 2 минуты):


 Неверный DB_PWD → понятная ошибка

 Неверный DB_SERVER → timeout / server not found
Зачем: в test_02 это оборачивается в DatabaseConnectionError.

Фаза 4 — Навык 4: DataFrame как контракт
Шаг 4.1 — Валидация схемы
Промпт агенту:

В fetch_metrics.py: если нет колонки из EXPECTED_COLUMNS — SystemExit с списком missing.
Выведи dtypes колонок и head(3).
Вы проверяете:


 Все 8 имён колонок (включая 5Percent с цифрой в начале)

 Year, Month — числа; метрики — float или nullable
Шаг 4.2 — Sparse-сценарии (как store_metrics_sparse)
Промпт агенту:

Добавь sql/03_seed_sparse_cases.sql (или блок в 02):
1) Store 2: есть survey, нет txn → TTS=NULL
2) Store 3: DeliveryTxnCount=0 → CustIssueDelivery=NULL
3) Store 4: только complaints
В NOTES.md — ожидаемые NULL для каждого случая.
Вы проверяете в SSMS и Python:

Store	Сценарий	TTS	CustIssueDelivery
1
полный
число
число
2
нет txn
NULL
?
3
0 delivery txn
?
NULL
Критерий: поведение совпадает с логикой CASE WHEN ... > 0 в SQL.

Фаза 5 — Готовность к переносу в test_02
Финальный чеклист (вы, не агент)
#	Проверка	✓
1
01_create_tables.sql + 02_seed_data.sql с нуля → те же данные
2
store_metric_monthly.sql = логика test_02
3
Golden row: SSMS = Python = NOTES.md
4
8 колонок, правильные имена
5
Sparse: NULL TTS / NULL issue rates
6
.env в gitignore, пароли не в репо
7
NOTES.md: connection string, driver, open items (Question_ID, ComplaintType mapping)
Промпт агенту для переноса (когда всё ✓):

Песочница готова. Сверь scripts/fetch_metrics.py с test_02/adapters/db_adapter.py:
- те же env-переменные
- тот же SQL-файл
- та же валидация EXPECTED_COLUMNS
Покажи diff и что нужно изменить только в test_02, не в песочнице.
Шаблоны промптов «на каждый день»
Начать сессию
Работаем в test_DB (SQL Server sandbox). Текущий шаг: [номер из методички].
Прочитай NOTES.md и sql/*.sql. Не меняй test_02. Сначала опиши план, потом делай.
Контроль после шага
Шаг [N] выполнен. Покажи:
1) какие файлы изменены
2) команду для проверки
3) фактический вывод
4) сравнение с NOTES.md golden row
Не переходи к следующему шагу без моего подтверждения.
Если что-то сломалось
Golden row не сходится. Store=[1], Month=[10].
Ожидание из NOTES: [вставить].
Факт из SSMS/Python: [вставить].
Отладь по CTE survey_monthly / complaint_monthly / txn_monthly. Не переписывай весь SQL.
Ограничить scope агента
Только sql/02_seed_data.sql и NOTES.md. Не трогай Python и не добавляй зависимости.
Карта шагов (кратко)
0.1 SQL Server доступен (SSMS)
0.2 Структура test_DB + uv add pandas pyodbc
1.1 01_create_tables.sql → 3 таблицы
1.2 NOTES: connection string
2.1 02_seed_data.sql + EXPECTED в NOTES (ручной расчёт)
2.2 store_metric_monthly.sql в SSMS по CTE → golden row ✓
3.1 fetch_metrics.py → та же строка что SSMS
3.2 ошибки подключения задокументированы
4.1 валидация 8 колонок
4.2 sparse seed + NULL-поведение
5.0 финальный чеклист → перенос в test_02
Что контролировать лично (агент часто ошибается)
Ручной расчёт golden row — всегда ваш, до SQL.
Question_ID = 1 в seed — иначе survey пустой.
Delivery vs counter — коды TRHE_SalesType и текст ComplaintType.
NULL vs 0 для issue rates при нулевом denominator.
Имя ODBC driver — должно совпадать с установленным в Windows.
Не смешивать golden row песочницы с fixtures/store_metrics_normal.csv из test_02 — это разные datasets.