# Методичка: упражнение Stage 1 (read-only)

**Проект:** `test_DB` — песочница  
**Режим:** A (read-only) — исходные таблицы на SQL Server **не меняются**  
**Источник в SSMS:** `SQLQuery12.sql`  
**Цель:** 4 навыка перед переносом в `test_02`

---

## 1. Зачем это упражнение

Вы тренируете только нижний слой данных (Stage 1 из `MULTI_METRIC_PLANNING_SPEC`). Остальное (Streamlit, planner, export, pytest) уже есть в `test_02` — туда не лезем.

| # | Навык | Результат |
|---|--------|-----------|
| 1 | Подключение к SQL Server через SSMS | Уверенно открываете БД и 3 таблицы |
| 2 | 3 таблицы → 1 analytical query | Рабочий `store_metric_monthly.sql` |
| 3 | Тот же SQL из Python | `pyodbc` + `pandas.read_sql` |
| 4 | DataFrame с 8 колонками | Контракт для основного проекта |

### Контракт на выходе (8 колонок)

`StoreID`, `Year`, `Month`, `5Percent`, `SurveyVolume`, `TTS`, `CustIssueDelivery`, `CustIssueCounter`

**Grain:** store × year × month, `StoreID < 500`.

### Три исходные таблицы

| Таблица | Ключ store | Дата | Роль |
|---------|------------|------|------|
| `McWeb_Survey` | `PrintStore` | `PrintDate` | 5Percent, SurveyVolume |
| `tbl_Complaint` | `StoreIndex` | `ComplaintDate` | жалобы delivery/counter |
| `tbl_TRHE_Transaction` | `StoreID` | `sale_Date` | TTS, txn по каналам |

---

## 2. Главное правило: Read-only

**Исходник на сервере — только чтение. Все изменения — только в `test_DB`.**

```
SQL Server (3 таблицы)  →  только SELECT в SSMS и Python
test_DB/                →  файлы, заметки, скрипты, вывод
test_02/                →  не трогать до финала
```

### Безопасно

- Открыть / сохранить `SQLQuery12.sql` на диске
- `SELECT`, `WITH` … `SELECT`, `DECLARE @var`
- `pandas.read_sql` с SELECT
- Записать результат в `NOTES.md` или CSV локально

### Запрещено на исходной БД

`INSERT`, `UPDATE`, `DELETE`, `MERGE`, `TRUNCATE`, `CREATE`, `DROP`, `ALTER`

> DDL и seed (`01_create_tables.sql`, `02_seed_data.sql`) — только **режим B** на отдельной БД `StoreMetricsSandbox`. В этой методичке их **нет**.

### Чеклист перед каждым F5 в SSMS

1. Правильный **server** и **database** в статус-баре SSMS
2. В тексте запроса **нет** DML/DDL (Ctrl+F: `INSERT`, `UPDATE`, `DELETE`, …)
3. Не выделен случайный фрагмент с опасным SQL
4. После Execute — в Results строки, в Messages **нет** «N rows affected» от DML

Подробнее: раздел **Read-only policy** в [`PLAYBOOK.md`](PLAYBOOK.md).

---

## 3. Схема работы

```
SSMS (SQLQuery12.sql, F5 checklist)
    ↓ SELECT only
SQL Server — McWeb_Survey, tbl_Complaint, tbl_TRHE_Transaction
    ↓ Save As
test_DB/sql/store_metric_monthly.sql
    ↓ pyodbc + read_sql
scripts/fetch_metrics.py → DataFrame (8 cols)
    ↓ сверка
NOTES.md (golden row)
```

---

## 4. Структура test_DB (что должно появиться)

```
test_DB/
├── sql/
│   ├── store_metric_monthly.sql      ← копия SQLQuery12
│   └── debug/
│       ├── verify_tables.sql
│       ├── spot_check_*.sql
│       ├── survey_monthly.sql        ← CTE по отдельности
│       ├── complaint_monthly.sql
│       ├── txn_monthly.sql
│       └── find_sparse_cases.sql
├── scripts/fetch_metrics.py
├── NOTES.md                          ← ваши расчёты и эталон
├── .env / .env.example
├── PLAYBOOK.md
├── METHODIC.md                       ← этот файл
└── .cursor/plan/read-only_sql_exercise.plan.md
```

**Не создавать в режиме A:** `sql/01_create_tables.sql`, `sql/02_seed_data.sql`.

---

## Фаза 0. Подготовка (вы + агент)

### Шаг 0.1 — Прочитать policy

- [`PLAYBOOK.md`](PLAYBOOK.md) → Read-only policy + чеклист F5
- Держите чеклист под рукой на всё упражнение

**Критерий:** понимаете, что F5 на исходнике = только SELECT.

---

### Шаг 0.2 — Сохранить SQL из SSMS в репозиторий

**Вы:**

1. SSMS → `SQLQuery12.sql`
2. File → Save As → `test_DB/sql/store_metric_monthly.sql`
3. Чеклист F5 → Execute → убедиться, что запрос работает

**Агент (по запросу):**

- Сравнить с `test_02/sql/store_metric_monthly.sql`
- Проверить: нет DML/DDL
- Зафиксировать отличия в `NOTES.md`

**Критерий:** SQL в repo = ваш рабочий запрос, только чтение.

---

### Шаг 0.3 — Зависимости и папки

```powershell
cd "C:\McDonalds\01_SOURCES(clean_code)\test_DB"
uv add pandas pyodbc
uv sync
```

**Критерий:** `uv sync` без ошибок; есть `sql/`, `scripts/`.

---

### Шаг 0.4 — Connection string

**Вы:** смотрите в SSMS — server name, database, способ входа.

**В `.env` (не в git):**

```
DB_DRIVER=ODBC Driver 17 for SQL Server
DB_SERVER=...
DB_DATABASE=...
DB_UID=...
DB_PWD=...
```

**Критерий:** SSMS и `.env` указывают на **одну и ту же** БД.

---

## Фаза 1. Навык 1 — SSMS и три таблицы

### Шаг 1.1 — Проверка доступа (только SELECT)

Чеклист F5 → выполнить:

```sql
SELECT TOP 5 * FROM McWeb_Survey;
SELECT TOP 5 * FROM tbl_Complaint;
SELECT TOP 5 * FROM tbl_TRHE_Transaction;
```

**Вы проверяете:**

- [ ] Три запроса вернули строки (или пустой результат без ошибки)
- [ ] В Messages нет DML «rows affected»

Сохранить как `sql/debug/verify_tables.sql`.

---

### Шаг 1.2 — Выбрать golden row

Выберите **одну** комбинацию store × year × month, где есть смысл сверять метрики, например:

`StoreID = 1`, `Year = 2024`, `Month = 10`

Запишите в `NOTES.md`:

```markdown
## GOLDEN_ROW
StoreID: 1
Year: 2024
Month: 10

### EXPECTED (заполнить вручную после шага 2.1)
| Метрика | Значение |
|---------|----------|
| 5Percent | |
| SurveyVolume | |
| TTS | |
| CustIssueDelivery | |
| CustIssueCounter | |
```

**Важно:** не берите цифры из `test_02/fixtures/store_metrics_normal.csv` — это другой dataset.

---

## Фаза 2. Навык 2 — analytical query

### Формулы для ручного расчёта (ваша работа)

| Метрика | Формула |
|---------|---------|
| **5Percent** | `100 × COUNT(Answer_Value=5) / COUNT(*)` при `Question_ID = 1` |
| **SurveyVolume** | `COUNT(*)` survey за месяц |
| **TTS** | `AVG(TRHE_StoredTime)` |
| **CustIssueDelivery** | `1000 × delivery_complaints / delivery_txn_sum` |
| **CustIssueCounter** | `1000 × counter_complaints / counter_txn_sum` |

**Правила из SQL:**

- Delivery txn: `TRHE_SalesType IN (2, 3)`
- Delivery complaint: `ComplaintType LIKE '%Delivery%'`
- Denominator = 0 → **NULL**, не 0

---

### Шаг 2.1 — Spot-check мелкими SELECT (до полного запроса)

Чеклист F5 перед **каждым** запросом.

Для golden store/month отдельно посчитайте:

**Survey:**

```sql
SELECT COUNT(*) AS SurveyVolume,
       SUM(CASE WHEN Answer_Value = 5 THEN 1 ELSE 0 END) AS TopBox
FROM McWeb_Survey
WHERE PrintStore = 1 AND Question_ID = 1
  AND YEAR(PrintDate) = 2024 AND MONTH(PrintDate) = 10;
```

**Complaints:**

```sql
SELECT
  SUM(CASE WHEN ComplaintType LIKE '%Delivery%' THEN 1 ELSE 0 END) AS DeliveryComplaints,
  SUM(CASE WHEN ComplaintType NOT LIKE '%Delivery%' OR ComplaintType IS NULL THEN 1 ELSE 0 END) AS CounterComplaints
FROM tbl_Complaint
WHERE StoreIndex = 1
  AND YEAR(ComplaintDate) = 2024 AND MONTH(ComplaintDate) = 10;
```

**Transactions:**

```sql
SELECT
  AVG(CAST(TRHE_StoredTime AS FLOAT)) AS TTS,
  SUM(CASE WHEN TRHE_SalesType IN (2, 3) THEN TRHE_Transaction ELSE 0 END) AS DeliveryTxnCount,
  SUM(CASE WHEN TRHE_SalesType NOT IN (2, 3) OR TRHE_SalesType IS NULL THEN TRHE_Transaction ELSE 0 END) AS CounterTxnCount
FROM tbl_TRHE_Transaction
WHERE StoreID = 1
  AND YEAR(sale_Date) = 2024 AND MONTH(sale_Date) = 10;
```

**Вы:** калькулятором считаете EXPECTED → заполняете `NOTES.md` **до** полного `store_metric_monthly.sql`.

**Критерий:** EXPECTED в NOTES заполнены вашей рукой.

---

### Шаг 2.2 — Полный запрос по CTE

Чеклист F5 → в SSMS выполняйте `store_metric_monthly.sql` **по частям**:

1. только `survey_monthly`
2. только `complaint_monthly`
3. только `txn_monthly`
4. `joined` + финальный `SELECT`

**Сверка для golden row:**

| CTE | Что сравнить с NOTES |
|-----|----------------------|
| survey_monthly | 5Percent, SurveyVolume |
| complaint_monthly | DeliveryComplaints, CounterComplaints |
| txn_monthly | TTS, DeliveryTxnCount, CounterTxnCount |
| финальный SELECT | все 8 колонок |

**Критерий:** строка Store/Year/Month в SSMS = `NOTES.md` (±0.01 на float).

**Если не сходится:**

| Симптом | Куда смотреть |
|---------|---------------|
| Пустой survey | `Question_ID`, фильтр `PrintStore < 500` |
| Неверные issues | mapping `ComplaintType` |
| Неверные rates | `TRHE_SalesType` 2,3 |
| 0 вместо NULL | denominator = 0 → должно быть NULL |

---

## Фаза 3. Навык 3 — Python (read-only)

### Шаг 3.1 — fetch_metrics.py

Скрипт должен:

1. Читать `.env`
2. `pyodbc.connect`
3. `pd.read_sql(store_metric_monthly.sql, conn)` — **только SELECT**
4. Проверить 8 колонок
5. Вывести golden row

```powershell
uv run python scripts/fetch_metrics.py
```

**Критерий:**

- [ ] Скрипт отработал без ошибки
- [ ] Golden row **= SSMS = NOTES.md**
- [ ] В коде нет DML

---

### Шаг 3.2 — Ошибки подключения (2 минуты)

Вручную сломайте в `.env` пароль или server — запишите текст ошибки в `NOTES.md`.  
В `test_02` это станет `DatabaseConnectionError`.

---

## Фаза 4. Навык 4 — DataFrame как контракт

### Шаг 4.1 — 8 колонок

Проверьте вывод скрипта:

```
df.shape[1] == 8
```

Имена **точно**:  
`StoreID`, `Year`, `Month`, `5Percent`, `SurveyVolume`, `TTS`, `CustIssueDelivery`, `CustIssueCounter`

---

### Шаг 4.2 — Sparse-кейсы (через SELECT, не INSERT)

Найдите на **реальных** данных примеры:

| Сценарий | Ожидание |
|----------|----------|
| Store с survey, без txn | `TTS = NULL` |
| `DeliveryTxnCount = 0` | `CustIssueDelivery = NULL` |

Запросы сохранить в `sql/debug/find_sparse_cases.sql`.  
Ожидаемые NULL — в `NOTES.md`.

---

## Фаза 5. Готовность к test_02

### Финальный чеклист

| # | Проверка | ✓ |
|---|----------|---|
| 1 | Все запросы — только SELECT; F5 checklist на каждом шаге | |
| 2 | `sql/store_metric_monthly.sql` = рабочий SQLQuery12 | |
| 3 | Golden: ручной расчёт = SSMS = Python = NOTES | |
| 4 | DataFrame: 8 колонок | |
| 5 | Sparse NULL задокументированы | |
| 6 | `.env` не в git; исходник не менялся | |
| 7 | Open items в NOTES (Question_ID, ComplaintType, имя txn-таблицы) | |

После всех галочек — сверка `fetch_metrics.py` с `test_02/adapters/db_adapter.py`.  
Изменения в `test_02` — только с вашего подтверждения.

---

## 5. Карта шагов (одним взглядом)

| Шаг | Вы делаете | Read-only gate |
|-----|------------|----------------|
| 0.1 | Читаете policy | — |
| 0.2 | Save SQLQuery12 → `sql/` | F5 + grep |
| 0.3 | `uv add pandas pyodbc` | нет DDL/seed |
| 0.4 | Проверяете `.env` = SSMS | — |
| 1.1 | `SELECT TOP 5` × 3 | F5 |
| 1.2 | Выбираете golden row | — |
| 2.1 | Spot-check + **ручной** EXPECTED | F5 |
| 2.2 | CTE debug → полный SQL | F5 |
| 3.1 | `fetch_metrics.py` | read_sql only |
| 4.1 | 8 колонок | — |
| 4.2 | `find_sparse_cases.sql` | F5 |
| 5.0 | Финальный чеклист | — |

---

## 6. Как управлять агентом

**Старт сессии:**

```
Шаг [N] из read-only плана. Режим A.
Чеклист F5 обязателен. Не переходи к N+1 без моего OK.
```

**Если агент предлагает INSERT/CREATE:**

```
Стоп. Режим A read-only. Только SELECT.
```

**После SSMS:**

```
Подтверди: не было DML «rows affected».
```

**Контроль после шага:**

```
Покажи: файлы, команду, вывод, сравнение с NOTES.md golden row.
```

---

## 7. Справочные файлы

| Файл | Назначение |
|------|------------|
| [`PLAYBOOK.md`](PLAYBOOK.md) | Policy, F5, промпты агенту |
| [`.cursor/plan/read-only_sql_exercise.plan.md`](.cursor/plan/read-only_sql_exercise.plan.md) | План с todos |
| `../test_02/sql/store_metric_monthly.sql` | Эталон SQL |
| `../test_02/db_schema.md` | Формулы и колонки |
| `../test_02/adapters/db_adapter.py` | Целевой Python-адаптер |
| [`NOTES.md`](NOTES.md) | Ваши расчёты и golden row |
