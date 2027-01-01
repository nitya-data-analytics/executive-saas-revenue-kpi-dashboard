# KPI Dictionary

Single source of truth for every metric on the dashboard. If a number appears on the report and is not defined here, it should not be on the report.

## Definitions

| Metric | Formula | Grain | Source | Business owner |
| --- | --- | --- | --- | --- |
| Total MRR | `SUM(mrr_balance)` for the selected month | Customer + month + plan | `fact_mrr_movements` | CFO |
| New MRR | `SUM(new_mrr)` where a customer starts billing | Customer + month | `fact_mrr_movements` | CRO |
| Expansion MRR | `SUM(expansion_mrr)` from upgrades or seat growth | Customer + month | `fact_mrr_movements` | CRO |
| Contraction MRR | `SUM(contraction_mrr)` from downgrades or seat reductions, stored positive | Customer + month | `fact_mrr_movements` | CRO |
| Churned MRR | `SUM(churn_mrr)` for subscriptions that ended, stored positive | Customer + month | `fact_mrr_movements` | CCO |
| Net New MRR | New + Expansion − Contraction − Churned | Month | Derived | CFO |
| Starting MRR | Total MRR − Net New MRR | Month | Derived | CFO |
| NRR % | (Starting MRR + Expansion − Contraction − Churned) ÷ Starting MRR | Month | `vw_retention_monthly` | CFO |
| GRR % | (Starting MRR − Contraction − Churned) ÷ Starting MRR | Month | `vw_retention_monthly` | CFO |
| MoM Growth % | (Current MRR − Prior month MRR) ÷ Prior month MRR | Month | Derived | FP&A |
| Active Customers | `DISTINCTCOUNT(customer_key)` where `is_active = 1` | Month | `fact_mrr_movements` | RevOps |
| New Customers | `DISTINCTCOUNT(customer_key)` where `new_mrr > 0` | Month | `fact_mrr_movements` | RevOps |
| Churned Customers | `DISTINCTCOUNT(customer_key)` where `churn_mrr > 0` | Month | `fact_mrr_movements` | Customer Success |
| Logo Churn % | Churned Customers ÷ Starting Customers | Month | Derived | Customer Success |
| ARPA | Total MRR ÷ Active Customers | Month | Derived | CFO |

## Rules and edge cases

1. **One month per view.** `mrr_balance` is a monthly balance, not a cumulative measure. Any card showing Total MRR must be filtered to a single month, otherwise the measure sums across months and overstates revenue.
2. **Sign convention.** Contraction and churn are stored as positive numbers and are subtracted in every formula. Negative values in those columns indicate a data pipeline defect, not a credit.
3. **NRR above 100%.** This means the existing customer base grew without new logos. It is a good outcome, not an error.
4. **GRR is capped at 100%.** If GRR exceeds 100%, expansion has leaked into the calculation. Check that `contraction_mrr` and `churn_mrr` are being subtracted.
5. **Active customer definition.** A customer counts as active if `is_active = 1` in that month, which is set at load time. A customer who churns has a final row with `is_active = 0` and the full remaining MRR in `churn_mrr`.
6. **Churn month treatment.** Churned MRR is recognised in the month the subscription ends, so churn is not double counted in later months.
7. **Currency.** All values are USD, unadjusted for FX. Multi-currency consolidation is out of scope for this model.

## Refresh and quality checks

Before publishing a month:
- `Total MRR` for the latest month should reconcile to the billing system's MRR report within rounding tolerance.
- `Net New MRR` summed from January should equal `Total MRR` for the latest month minus the first month's MRR.
- `Churned Customers` must never exceed `Starting Customers`.
- Every fact row must join to a valid `dim_date`, `dim_customer` and `dim_plan`. The foreign keys enforce this, so a failed load is a pipeline alarm rather than a silent gap.
