# Dashboard & Analytics Spec

## Overview

Role-scoped KPI dashboards and backlog views. Claims Users and Investigators see their own cases; Administrators see everything. All views support Excel export.

## Overview Dashboard Screen (from UI/UX mockups)

### KPI Tiles (top row)
- **Claims received** — total count with breakdown (e.g., "2 cashless, 3 reimbursement")
- **Clocks at risk** — count of cases nearing TAT deadline (e.g., "2 — Both on the 2 hour cashless clock")
- **Sent for investigation** — ratio (e.g., "1 of 5")
- **Cases waiting with no backup** — count of cases in `pending_assignment` with no eligible investigator

### TAT Watchlist (main area)
- Cases sorted by TAT urgency (least time remaining first)
- Each row: case display ID + claimant name, claim type, waiting on status, time remaining
- Clicking a case navigates to case detail

### Investigator Workload (right sidebar)
- Bar chart or list showing each investigator's active case count
- Investigators sorted by caseload (highest first)

## Backlog / Case Queue (Landing Page)

### Filter Tabs
- All | Pending | In Progress | On Hold | Over TAT
- Each tab shows count

### Case List Table
- Columns: Case (display ID + claimant name), Claim type, Waiting on (badge), Clock (time remaining)
- Clicking a row opens the case detail
- Selected row shows preview sidebar with case summary

### Preview Sidebar
- Case display ID + claimant name
- Waiting on (with badge)
- Brief description of what is being waited on
- TAT clock (prominent)
- "Open this case" button

### Quick Search (sidebar)
- "Find case" input: search by case number or claimant name
- Results appear inline

## Analytics Queries (backed by OpenSearch)

### KPIs
- **Cases by status:** COUNT grouped by status, filterable by date range, TPA
- **Average TAT by stage:** AVG(time_in_stage) for each status, by claim type
- **Investigation rate:** Cases sent to investigation / total cases
- **Over-TAT rate:** Cases that breached TAT / total cases
- **Investigator performance:** Cases per investigator, avg investigation time, acceptance rate
- **Resolution breakdown:** Approved vs. repudiated, by TPA
- **Pipeline processing time:** Avg time from intake to pending_review

### Role Scoping
- **Claims User:** Sees KPIs for cases in their assigned TPA(s)
- **Investigator:** Sees KPIs for cases assigned to them
- **Admin:** Sees KPIs across all cases, filterable by TPA

### Date Range
- Default: last 30 days
- Selectable: today, 7 days, 30 days, 90 days, custom range

## Excel Export

### What is exported
- Dashboard view: summary KPIs as a formatted table
- Backlog view: full filtered case list with all visible columns
- Format: `.xlsx` with header row, auto-sized columns

### Endpoint
- `GET /api/v1/dashboard/export?format=xlsx&status=in_progress&date_from=...&date_to=...`
- Returns binary Excel file
- Generated server-side using openpyxl or similar
- Same TPA scoping as the dashboard view

## Implementation Notes

### OpenSearch Indexing
- Cases are indexed into OpenSearch on every status change
- Index document includes: case ID, display ID, claimant name, claim type, status, TPA, assigned investigator, TAT deadline, timestamps
- Near-real-time: index update within 1 second of case write

### Dashboard API
- Dashboard data comes from `GET /api/v1/dashboard/kpis`
- Backlog data comes from `GET /api/v1/cases` with filters
- Search data comes from `GET /api/v1/cases/search`
- OpenSearch handles aggregation queries for KPIs; Aurora handles transactional reads

### Performance
- Dashboard KPIs should load in < 2 seconds
- Case list pagination: cursor-based, 25 items per page
- OpenSearch aggregation queries should be pre-optimised with appropriate index mappings
