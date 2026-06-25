# test_DB — Stage 1 SQL Server Sandbox

Песочница для упражнения **MULTI_METRIC_PLANNING_SPEC** (режим A, read-only):  
SQL Server → `store_metric_monthly.sql` → pyodbc/pandas → DataFrame с **8 колонками**.

Целевой проект с UI и planner — **`test_02`** (в этот репозиторий не входит).

## Быстрый старт

```powershell
cd test_DB
copy .env.example .env
# Заполните DB_SERVER, DB_DATABASE, DB_DRIVER
uv sync
uv run python scripts/fetch_metrics.py
```

## Подключение (`.env`)

| Переменная | Описание |
|------------|----------|
| `DB_DRIVER` | Напр. `ODBC Driver 17 for SQL Server` |
| `DB_SERVER` | Хост и порт, напр. `ERP,1433` |
| `DB_DATABASE` | Имя БД, напр. `AP` |
| `DB_UID` / `DB_PWD` | Опционально; пусто = Windows Trusted Connection |

Секреты не коммитить — `.env` в `.gitignore`.

## Контракт DataFrame

**Grain:** store × year × month (`StoreID < 500`).

| Колонка | Описание |
|---------|----------|
| `StoreID`, `Year`, `Month` | Ключ периода |
| `5Percent` | Top-box % (Answer_Value=5) |
| `SurveyVolume` | Число ответов survey |
| `TTS` | Avg time to serve (минуты) |
| `CustIssueDelivery` | Issues per 1 000 delivery txn |
| `CustIssueCounter` | Issues per 1 000 counter txn |

## Источники (корпоративная БД AP)

| Роль | Таблица |
|------|---------|
| Survey | `McWeb_Survey` (`PrintStore`, `PrintDate`) |
| Complaints | `tbl_Complaint` (`StoreIndex`, `ComplaintDate`) |
| Transactions | **`dbo.AABO_TransH`** (`StoreID`, `sale_Date`) |

> В шаблоне `test_02` указана `tbl_TRHE_Transaction` — в AP используется **`AABO_TransH`**.

## Структура репозитория

```
sql/
  store_metric_monthly.sql    # analytical query (read-only)
  debug/                      # verify, spot-check, CTE, sparse cases
scripts/
  fetch_metrics.py            # pyodbc + pandas.read_sql
NOTES.md                      # golden row, сверки, open items
METHODIC.md / PLAYBOOK.md     # методичка и read-only policy
```

## Read-only policy

На SQL Server — **только SELECT** / CTE.  
Запрещено: INSERT, UPDATE, DELETE, DDL на исходных таблицах.  
Подробнее: [`PLAYBOOK.md`](PLAYBOOK.md).

## Golden row (пример сверки)

`StoreID=107`, `Year=2026`, `Month=6` — см. [`NOTES.md`](NOTES.md).

## Open items (перед переносом в test_02)

- **`Question_ID`** для 5% (в AP нет `Question_ID=1`; кандидат `10010`)
- **`QSC_Index0`** — фильтр complaints уточнить с бизнесом
- Экспорт рабочего **`SQLQuery12`** из SSMS при необходимости

## Legacy (не для Stage 1)

`main.py`, `src/db/*` — SQLite sandbox; для SQL Server Stage 1 не использовать.

## Документация

| Файл | Назначение |
|------|------------|
| [`NOTES.md`](NOTES.md) | Результаты сверок, sparse cases, handoff |
| [`METHODIC.md`](METHODIC.md) | Пошаговая методичка |
| [`PLAYBOOK.md`](PLAYBOOK.md) | F5 checklist, промпты |
| [`db_schema.md`](db_schema.md) | Маппинг таблиц и формулы |
