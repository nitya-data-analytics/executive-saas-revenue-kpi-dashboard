# Tableau (optional)

The same MySQL reporting views power an optional Tableau version of the dashboard, included to show the semantic layer is BI-tool agnostic.

To rebuild it:
1. Connect Tableau Desktop to MySQL, database `saas_revenue_dw`, and select `vw_mrr_monthly`, `vw_retention_monthly` and `vw_mrr_by_segment`.
2. Create the same 1-to-many relationships on `year_month` between the monthly view and the segment view.
3. Recreate the four headline KPIs as calculated fields using the definitions in `../docs/kpi_dictionary.md`.
4. Export the workbook as `saas_revenue_kpi.twbx` into this folder.

The Power BI report in `/powerbi` is the primary deliverable; this folder exists so the metric definitions are demonstrably tool-independent.
