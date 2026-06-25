# Database schema and metric mapping (V1)

Source tables available via SQL access. Analytical grain: **one row per StoreID × Year × Month**.

## 1. Transaction table (TRHE)

**Table name:** `tbl_TRHE_Transaction` _(confirm with DBA — columns documented below)_

| Column | Type | V1 use |
|---|---|---|
| `StoreID` | int | Store key |
| `sale_Date` | datetime | Year / Month |
| `TRHE_StoredTime` | int | **TTS** — average minutes per store/month |
| `TRHE_SalesType` | int | Channel split for issue-rate denominators |
| `TRHE_Transaction` | int | Transaction count |

**TTS formula:** `AVG(TRHE_StoredTime)` per store/month.

## 2. tbl_Complaint

| Column | Type | V1 use |
|---|---|---|
| `StoreIndex` | int | Store key (= StoreID) |
| `ComplaintDate` | datetime | Year / Month |
| `ComplaintType` | nvarchar | Split delivery vs counter complaints |
| `QSC_Index0` | int | Filter restaurant-relevant (use = 1) |

**Issue rates:** `1000 × complaints / txn_count` per channel (see `sql/store_metric_monthly.sql`).

## 3. McWeb_Survey

| Column | Type | V1 use |
|---|---|---|
| `PrintStore` | int | Store key |
| `PrintDate` | datetime | Year / Month |
| `Question_ID` | int | Filter satisfaction question _(TBD value)_ |
| `Answer_Value` | int | Top box = 5 for **5Percent** |
| `SurveyVolume` | derived | `COUNT(*)` per store/month — weights for chain score |

**5Percent formula:** `100 × COUNT(Answer_Value=5) / COUNT(*)`.

## Output contract (store_metric_monthly.sql)

| Column | Description |
|---|---|
| `StoreID` | Store identifier (`< 500`) |
| `Year`, `Month` | Calendar period |
| `5Percent` | Survey top-box % |
| `SurveyVolume` | Response count (weights) |
| `TTS` | Avg experience time (minutes) |
| `CustIssueDelivery` | Issues per 1,000 delivery txns |
| `CustIssueCounter` | Issues per 1,000 counter txns |

## Open items (stakeholder sign-off)

1. Transaction table exact name
2. `Question_ID` for 5% score
3. `ComplaintType` → delivery vs counter mapping
4. `TRHE_SalesType` codes for delivery vs counter denominators

## Local dev without DB

Synthetic fixtures (phase A) — regenerate with:

```powershell
uv run python scripts/generate_store_metrics.py
```

| File | Purpose |
|---|---|
| `fixtures/store_metrics_normal.csv` | Primary offline/E2E dataset (5 stores, 2024-10..12) |
| `fixtures/store_metrics_sparse.csv` | Null TTS, survey-only months, missing rows |
| `fixtures/store_metrics_edge.csv` | Boundary values (0/100 5%, zero issues) |
| `fixtures/store_metrics_sample.csv` | Legacy 3-store sample (fallback if normal missing) |

`load_from_fixture()` prefers `store_metrics_normal.csv` when present; otherwise `store_metrics_sample.csv`.

### Synthetic reference month (golden chain baselines)

**Reference month:** `SYNTHETIC_REFERENCE_MONTH = (2024, 10)` in `models/metrics.py`.

**Source:** `fixtures/store_metrics_normal.csv` (seed `42`, 5 stores, Oct–Dec 2024).

**Computation:** `get_baseline_values(df, (2024, 10))` → `chain` per metric (`five_percent` uses survey-volume weights; others use store mean).

| metric_id | display_name | chain baseline |
|---|---|---:|
| `five_percent` | 5% Score | 70.954405 |
| `tts` | Time to Serve | 172.500000 |
| `cust_issue_delivery` | Customer Issues (Delivery) | 2.360000 |
| `cust_issue_counter` | Customer Issues (Counter) | 1.780000 |

Regenerate fixtures and re-print baselines:

```powershell
uv run python scripts/generate_store_metrics.py
```

Use these values for phase A regression checks before real DB spot-check (phase B).
