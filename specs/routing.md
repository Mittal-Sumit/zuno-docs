# Investigator Routing & Assignment Spec

## Overview

When a Claims User decides to send a case for investigation, the platform auto-assigns an investigator using a routing algorithm. The investigator must accept or reject before the case is marked "In Progress." If no investigator is eligible, a supervisor is alerted for manual assignment.

## Routing Algorithm

### Inputs (per investigator)
- **Required TAT remaining:** how urgently the case needs assignment
- **Current caseload:** number of active (accepted, in-progress) cases
- **Location:** investigator's geographic area vs. hospital/claimant location
- **Leave status:** whether the investigator is on leave or unavailable
- **Skills / TPA specialisation:** some investigators specialise in certain TPAs or claim types

### Scoring Logic

1. **Filter:** Remove investigators who are:
   - On leave / unavailable
   - At maximum caseload (configurable threshold, e.g., 10 active cases)
   - Not skilled for this claim's TPA or type

2. **Score** remaining investigators (higher = better fit):
   - `location_score`: proximity to the claimant/hospital location (closest = highest)
   - `capacity_score`: fewer active cases = higher score (inverse of caseload)
   - `tat_urgency_bonus`: if TAT < 50% remaining, weight capacity and location more heavily
   - `specialisation_score`: bonus if investigator is specialised in this TPA

3. **Select** the highest-scoring investigator

4. **If no investigator is eligible:**
   - Alert the supervisor (notification + email)
   - Case stays in `pending_assignment` status
   - Supervisor can manually assign via the reassign endpoint

### Configurable Parameters (System Administrator)
- Maximum caseload per investigator
- Weight factors for location, capacity, specialisation
- TAT urgency threshold (percentage of TAT remaining that triggers urgency mode)

## Assignment Flow

```
Case reaches "pending_assignment"
  │
  ├─ Routing algorithm runs
  │   ├─ Eligible investigator found
  │   │   ├─ Case status → "assigned"
  │   │   ├─ Notification sent to investigator
  │   │   └─ Investigator has [configurable, e.g., 30 min] to accept/reject
  │   │       ├─ ACCEPT → status → "under_investigation"
  │   │       ├─ REJECT (with reason) → re-run routing (exclude this investigator)
  │   │       └─ TIMEOUT → treat as reject, re-run routing
  │   │
  │   └─ No eligible investigator
  │       ├─ Supervisor alert sent
  │       └─ Case stays "pending_assignment" until manual assignment
  │
  └─ Manual assignment by Claims User or Admin
      ├─ Case status → "assigned"
      └─ Notification sent to new investigator
```

## Reassignment

Reassignment can be triggered by:
1. **Investigator rejection** → auto-reassign to next eligible
2. **Investigator goes on leave** while case is assigned → auto-reassign
3. **Manual reassignment** by Claims User or Admin (with reason)
4. **No response timeout** → auto-reassign

Each reassignment:
- Records an audit event with reason
- Notifies the old investigator (if applicable) and new investigator
- Does NOT reset the TAT clock

## Data Model

### Investigator Profile (stored in `users` table)
```
- user_id (FK to users)
- max_caseload (integer, default 10)
- location (string — city/region)
- tpa_specialisations (array of TPA IDs)
- claim_type_specialisations (array: cashless, reimbursement)
- is_available (boolean — toggled by leave/availability)
- leave_start (date, nullable)
- leave_end (date, nullable)
```

### Assignment Record (stored in `assignments` table)
```
- id (UUID)
- case_id (FK to cases)
- investigator_id (FK to users)
- assigned_at (timestamp)
- accepted_at (timestamp, nullable)
- rejected_at (timestamp, nullable)
- rejection_reason (text, nullable)
- status (assigned | accepted | rejected | reassigned | timed_out)
- routing_score (float — for debugging)
- is_manual (boolean — was this a manual assignment)
```

## Edge Cases

- **All investigators at max caseload:** Supervisor alert, manual assignment required
- **Investigator on leave but has accepted cases:** Those cases should be reassigned
- **Multiple reassignment cycles:** After 3 failed auto-assignments, escalate to supervisor
- **Same investigator rejected then becomes eligible again:** Exclude previously-rejected investigators from re-routing for the same case
