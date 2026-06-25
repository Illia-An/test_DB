# NOTES — test_DB Stage 1 (режим A, read-only)

## Режим работы

- **Режим A:** SQL Server (`McWeb_Survey`, `tbl_Complaint`, `dbo.AABO_TransH`) — только `SELECT` / CTE.
- **Запрещено на исходнике:** INSERT, UPDATE, DELETE, MERGE, TRUNCATE, CREATE, DROP, ALTER.
- **Артефакты:** только в `test_DB`. `test_02` не меняем.
- **F5 checklist:** см. `PLAYBOOK.md` перед каждым Execute в SSMS.

---

## Шаг 0.2 — экспорт `store_metric_monthly.sql`

| Проверка | Результат |
|----------|-----------|
| grep DML/DDL (`INSERT`, `UPDATE`, `DELETE`, `MERGE`, `TRUNCATE`, `CREATE TABLE`, `DROP TABLE`, `ALTER TABLE`) | **PASS** |
| diff с `test_02/sql/store_metric_monthly.sql` | **2 отличия** (txn-таблица, QSC) — см. Фаза 5 |
| F5 в SSMS на корпоративной БД | проверено pyodbc (read-only) |
| Экспорт `SQLQuery12.sql` из SSMS | **не выполнен** — open item |

### Источник файла в repo

`SQLQuery12.sql` на диске **не найден**. В `sql/store_metric_monthly.sql` сейчас лежит копия эталона из `test_02` (SELECT-only, совпадает с контрактом 8 колонок).

**Ваше действие (если SQLQuery12 отличается):**

1. SSMS → `SQLQuery12.sql` → File → Save As → перезаписать `test_DB/sql/store_metric_monthly.sql`
2. Чеклист F5 → Execute
3. Сообщить агенту — пересчитаем diff и обновим эту секцию

**После F5 подтвердите:** в Messages нет «N row(s) affected» от DML.

### Open items (из SQL-комментариев)

| Item | Значение в SQL | Статус |
|------|----------------|--------|
| Question_ID для 5% | `@SatisfactionQuestionID = 1` | **в `AP` нет строк с Question_ID=1**; топ: `10010`, `10012`, … — уточнить с бизнесом |
| Имя txn-таблицы | `dbo.AABO_TransH` | **подтверждено** (в `AP`; было placeholder `tbl_TRHE_Transaction`) |
| ComplaintType mapping | `LIKE '%Delivery%'` | проверить на реальных данных |
| `QSC_Index0` | был `=1 OR NULL` в шаблоне | **убран для AP** (2.2); stakeholder TBD |

---

## Шаг 0.3 — зависимости и структура

| Проверка | Результат |
|----------|-----------|
| `uv add pandas pyodbc` | OK — pandas 3.0.3, pyodbc 5.3.0 |
| `uv sync` | OK, без ошибок |
| `sql/` | есть (`store_metric_monthly.sql`) |
| `sql/debug/` | есть (`verify_tables.sql`) |
| `scripts/` | создана (пустая) |
| `01_create_tables.sql` / `02_seed_data.sql` | **не созданы** (режим A) |

---

## Шаг 0.4 — connection string

| Параметр | SSMS | `.env` |
|----------|------|--------|
| Server | `ERP,1433` | `DB_SERVER=ERP,1433` |
| Database | `AP` | `DB_DATABASE=AP` |
| Driver | ODBC 17/18 installed | `DB_DRIVER=ODBC Driver 17 for SQL Server` |
| Auth | Windows Authentication | `DB_UID`/`DB_PWD` пустые → `Trusted_Connection=yes` |

Установленные ODBC-драйверы (Windows): **ODBC Driver 17**, **ODBC Driver 18** for SQL Server.

`.env.example` обновлён под формат `test_02/adapters/db_adapter.py`.

### Проверка Python (read-only)

```
Auth: Windows (Trusted Connection)
Server: ERP,1433 | Database: AP | Driver: ODBC Driver 17 for SQL Server
Connected: ERP / AP
SELECT TOP 1: 1
Connection test: OK
```

---

## Шаг 1.1 — проверка доступа к 3 таблицам

**Файл:** `sql/debug/verify_tables.sql` (только SELECT, grep DML/DDL: PASS)

**БД:** `ERP` / `AP` (как в `.env`)

| Таблица | Результат (read-only SELECT TOP 5) |
|---------|-------------------------------------|
| `McWeb_Survey` | **OK** — 5 строк, 16 колонок |
| `tbl_Complaint` | **OK** — 5 строк, 8 колонок |
| `dbo.AABO_TransH` | **OK** — 5 строк (txn-таблица, подтверждено пользователем) |

DML в Messages: **нет** (только SELECT).

**Обновлено:** `store_metric_monthly.sql` и `verify_tables.sql` — `tbl_TRHE_Transaction` заменён на `dbo.AABO_TransH`.

---

## Шаг 1.2 — golden row

Выбрана комбинация для первой **полной сверки** на реальных данных в `AP`.

> Методичка предлагает `StoreID=1, Year=2024, Month=10` — в `AP` нет данных за 2024. Переключено на **107 / 2026 / 6** (все три источника с ненулевыми counts).

## GOLDEN_ROW

```
StoreID: 107
Year: 2026
Month: 6
```

### Покрытие источников (read-only проверка)

| Источник | Store 107 / 2026 / 6 | Комментарий |
|----------|----------------------|-------------|
| `McWeb_Survey` | **3 401** строк | `@Question_ID=1` → **0** — open item (топ ID: `10010`, …) |
| `dbo.AABO_TransH` | **7 960** txn | OK |
| `tbl_Complaint` | **55** жалоб | при `QSC_Index0=1 OR NULL` → **0** — open item |

### EXPECTED (spot-check шаг 2.1 — формулы METHODIC)

Расчёт по `sql/debug/spot_check_store107_2026_06.sql` (read-only, Python сверка 2026-06-25).

**Промежуточные значения:**

| Источник | Поле | Значение |
|----------|------|----------|
| Survey (`Question_ID=1`) | SurveyVolume | 0 |
| Survey | TopBox (Answer_Value=5) | 0 |
| Complaints | DeliveryComplaints | 0 |
| Complaints | CounterComplaints | 55 |
| Txn | TTS | 280.8927 |
| Txn | DeliveryTxnCount | 2771 |
| Txn | CounterTxnCount | 5119 |

**Формулы → EXPECTED:**

| Метрика | Расчёт | Значение |
|---------|--------|----------|
| 5Percent | `100 × TopBox / SurveyVolume` | **NULL** (SurveyVolume=0) |
| SurveyVolume | COUNT(*) | **0** |
| TTS | AVG(TRHE_StoredTime) | **280.89** |
| CustIssueDelivery | `1000 × 0 / 2771` | **0** (denominator > 0) |
| CustIssueCounter | `1000 × 55 / 5119` | **10.74** |

| Метрика | EXPECTED |
|---------|----------|
| 5Percent | NULL |
| SurveyVolume | 0 |
| TTS | 280.89 |
| CustIssueDelivery | 0 |
| CustIssueCounter | 10.74 |

**Проверка 2.1 (закрыт):** read-only pyodbc, `ERP` / `AP`, 2026-06-25 — эквивалент F5. DML не выполнялся.

| Метрика | EXPECTED | ACTUAL | ✓ |
|---------|----------|--------|---|
| 5Percent | NULL | NULL | OK |
| SurveyVolume | 0 | 0 | OK |
| TTS | 280.89 | 280.89 | OK |
| CustIssueDelivery | 0 | 0 | OK |
| CustIssueCounter | 10.74 | 10.74 | OK |

---

## Шаг 2.1 — spot-check SQL ✓

**Файл:** `sql/debug/spot_check_store107_2026_06.sql`  
grep DML/DDL: PASS (только SELECT).  
**Статус:** закрыт — EXPECTED подтверждён read-only pyodbc (`ERP` / `AP`).

## Шаг 2.2 — CTE debug + полный SELECT ✓ (с оговоркой)

**Golden row:** 107 / 2026 / 6  
**Проверка:** read-only pyodbc, `ERP` / `AP`  
**SQL:** `store_metric_monthly.sql` — убран фильтр `QSC_Index0` (как spot-check 2.1; в `AP` значения -1/0)

**Debug-файлы:** `sql/debug/survey_monthly.sql`, `complaint_monthly.sql`, `txn_monthly.sql`

### CTE vs NOTES (промежуточные)

| CTE | Поле | NOTES | FACT | ✓ |
|-----|------|-------|------|---|
| survey_monthly | 5Percent | NULL | нет строки | OK |
| survey_monthly | SurveyVolume | 0 | нет строки → NULL в JOIN | WARN |
| complaint_monthly | DeliveryComplaints | 0 | 0 | OK |
| complaint_monthly | CounterComplaints | 55 | 55 | OK |
| txn_monthly | TTS | 280.89 | 280.89 | OK |
| txn_monthly | DeliveryTxnCount | 2771 | 2771 | OK |
| txn_monthly | CounterTxnCount | 5119 | 5119 | OK |

### Финальный SELECT (8 колонок)

| Метрика | NOTES | FACT | ✓ |
|---------|-------|------|---|
| 5Percent | NULL | NULL | OK |
| SurveyVolume | 0 | NULL | WARN (0 vs NULL при `Question_ID=1`) |
| TTS | 280.89 | 280.89 | OK |
| CustIssueDelivery | 0 | 0 | OK |
| CustIssueCounter | 10.74 | 10.74 | OK |

**Критерий ±0.01:** 4/5 метрик OK; **1 WARN** — survey при `Question_ID=1` (open item).

### Open item для stakeholder

| Item | Статус |
|------|--------|
| `Question_ID` | `1` → 0 строк; кандидат `10010` (434 ответа, ~91.47% для golden row) |
| `QSC_Index0` | фильтр убран для `AP`; уточнить бизнес-правило |

---

## Шаг 3.1 — fetch_metrics.py ✓

**Команда:** `uv run python scripts/fetch_metrics.py`

**Проверка (read-only):**

```
df.shape: (4227, 8)
Golden row 107/2026/6:
  5Percent: None
  SurveyVolume: None
  TTS: 280.8927…
  CustIssueDelivery: 0.0
  CustIssueCounter: 10.7443…
```

| Критерий | ✓ |
|----------|---|
| Скрипт без ошибки | OK |
| 8 колонок | OK |
| Golden row = NOTES 2.2 FACT (±0.01) | OK (SurveyVolume WARN как в 2.2) |
| DML в скрипте | нет (только `read_sql` + SELECT file) |

---

## Шаг 3.2 — типичные ошибки подключения

Проверено read-only: временные неверные значения в env (рабочий `.env` **не изменён**).  
В `test_02` такие ошибки оборачиваются в `DatabaseConnectionError` (`adapters/db_adapter.py`).

### Неверный `DB_SERVER`

```
pyodbc.OperationalError: ('08001', '[08001] [Microsoft][ODBC Driver 17 for SQL Server]TCP Provider: No such host is known.
 (11001) (SQLDriverConnect); ... Login timeout expired ... Server is not found or not accessible. ...')
```

Тест: `DB_SERVER=INVALID_HOST,9999`

### Неверный `DB_DRIVER`

```
pyodbc.InterfaceError: ('IM002', '[IM002] [Microsoft][ODBC Driver Manager] Data source name not found and no default driver specified (0) (SQLDriverConnect)')
```

Тест: `DB_DRIVER=ODBC Driver 99 for SQL Server`

### Неверный `DB_PWD` / SQL login

```
pyodbc.InterfaceError: ('28000', "[28000] ... [SQL Server]Login failed for user 'baduser'. (18456) (SQLDriverConnect)")
```

Тест: `DB_UID=baduser`, `DB_PWD=badpassword` (вместо Windows Trusted Connection)

### Ручная проверка (2 мин)

1. В `.env` временно: `DB_SERVER=INVALID_HOST,9999` → `uv run python scripts/fetch_metrics.py` → скопировать ошибку  
2. Вернуть `DB_SERVER=ERP,1433`  
3. Опционально: неверный `DB_DRIVER` или `DB_UID`/`DB_PWD`

---

## Шаг 4.1 — DataFrame контракт (8 колонок) ✓

**Команда:** `uv run python scripts/fetch_metrics.py`

| Проверка | Результат |
|----------|-----------|
| `df.shape[1] == 8` | **True** |
| Имена колонок | `StoreID`, `Year`, `Month`, `5Percent`, `SurveyVolume`, `TTS`, `CustIssueDelivery`, `CustIssueCounter` |
| Лишние колонки | нет |
| `SystemExit` при missing | в `validate_columns()` |

**dtypes (факт):**

| Колонка | dtype |
|---------|-------|
| StoreID, Year, Month | int64 |
| 5Percent, SurveyVolume | object (NULL из SQL) |
| TTS, CustIssueDelivery, CustIssueCounter | float64 |

`head(3)` печатается скриптом; первая строки могут быть sparse (NULL/NaN) — нормально для реальной БД.

---

## Шаг 4.2 — sparse-кейсы (SELECT only) ✓

**Файл:** `sql/debug/find_sparse_cases.sql`  
grep DML/DDL: PASS (только SELECT / CTE)

### Case A — survey есть, txn нет → `TTS = NULL`

| Поле | Значение |
|------|----------|
| StoreID | **65** |
| Year | **2026** |
| Month | **6** |
| SurveyVolume (любой `Question_ID`) | **14** |
| txn за месяц | **нет** |
| **Ожидание** | `TTS = NULL` в join (нет `txn_monthly`) |

> При `Question_ID=1` в полном SQL `SurveyVolume` для Store 65 может не попасть в CTE; sparse-поведение `TTS=NULL` подтверждается discovery-запросом и строками без txn в `store_metric_monthly.sql`.

### Case B — `DeliveryTxnCount = 0` → `CustIssueDelivery = NULL`

| Поле | Значение |
|------|----------|
| StoreID | **253** |
| Year | **2026** |
| Month | **5** |
| DeliveryTxnCount | **0** |
| CounterTxnCount | **1** |
| **Ожидание** | `CustIssueDelivery = NULL` (`CASE WHEN DeliveryTxnCount > 0`) |

**Проверка в полном SQL (pyodbc):** Store 253/2026/5 → `TTS=9.0`, `CustIssueDelivery=NULL`, `CustIssueCounter=NULL`.

Альтернативный пример discovery: Store **80** / **2025** / **5** (DeliveryTxn=0, `CustIssueDelivery=NULL`).

---

## Фаза 5 — финальный чеклист (готовность к test_02)

| # | Проверка | ✓ | Комментарий |
|---|----------|---|-------------|
| 1 | Все запросы — только SELECT; F5 checklist | **✓** | grep `sql/**/*.sql` — DML/DDL нет; `fetch_metrics.py` — только `read_sql` |
| 2 | `sql/store_metric_monthly.sql` = рабочий SQLQuery12 | **△** | `SQLQuery12.sql` на диск **не экспортирован**; SQL адаптирован под `AP` (см. diff с `test_02` ниже) |
| 3 | Golden: расчёт = SQL = Python = NOTES | **△** | 107/2026/6: TTS, issue rates **OK** (±0.01); `SurveyVolume` **WARN** (0 vs NULL, `Question_ID=1`) |
| 4 | DataFrame: 8 колонок | **✓** | `df.shape[1]==8`, имена = контракт (шаг 4.1) |
| 5 | Sparse NULL задокументированы | **✓** | `sql/debug/find_sparse_cases.sql` + секция 4.2 |
| 6 | `.env` не в git; исходник не менялся | **✓** | `.gitignore` → `.env`; на сервере только SELECT |
| 7 | Open items в NOTES | **✓** | `Question_ID`, `ComplaintType`, `QSC_Index0`; txn = `AABO_TransH` |

**Итог Stage 1 (test_DB):** песочница **готова для handoff** с оговорками по п.2–3 (stakeholder: `Question_ID`, опционально экспорт `SQLQuery12`).

### Diff `store_metric_monthly.sql` vs `test_02`

| Отличие | test_DB (`AP`) | test_02 (шаблон) |
|---------|----------------|------------------|
| Txn-таблица | `dbo.AABO_TransH` | `tbl_TRHE_Transaction` |
| Complaints filter | без `QSC_Index0` | `QSC_Index0 = 1 OR NULL` |

### Diff `fetch_metrics.py` vs `test_02/adapters/db_adapter.py`

| Аспект | test_DB `scripts/fetch_metrics.py` | test_02 `db_adapter.py` |
|--------|-----------------------------------|-------------------------|
| `EXPECTED_COLUMNS` | идентичны (8 имён) | то же |
| Connection string | `DB_DRIVER/SERVER/DATABASE`, Trusted Connection | то же |
| `DB_CONNECTION_STRING` | поддерживается | поддерживается |
| Загрузка SQL | `sql/store_metric_monthly.sql` | то же путь относительно root |
| Ошибки БД | `SystemExit` / raw `pyodbc` | `DatabaseConnectionError` |
| API | CLI `main()` + print golden/dtypes | `fetch_store_metrics()` → DataFrame |
| Валидация колонок | missing + count==8 + no extra | только missing |
| Timeout | 120s | 30s |

**Для переноса в test_02 (только с вашим OK):**

1. Подставить AP-проверенный `store_metric_monthly.sql` (или параметризовать table/QSC/Question_ID).
2. В `db_adapter.py` уже есть нужный каркас — менять минимально.
3. Закрыть open items: `Question_ID` (кандидат `10010`), правило `QSC_Index0`.

`test_02` **не изменён** в этой сессии.

---

## Legacy (не использовать для Stage 1)

- `main.py`, `src/db/*` — SQLite sandbox
- `.env`: `DB_TYPE=sqlite` — legacy, не для SQL Server Stage 1
