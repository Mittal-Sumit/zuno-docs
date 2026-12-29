# Case Lifecycle & State Machine

## Case Statuses

```
created                → Case just received, pipeline processing starts
processing             → Pipeline running (OCR, extraction, classification)
consistency_check      → Consistency check results available, awaiting review
pending_review         → Claims User reviewing flags + fraud signals
pending_scoring        → Submitted to fraud model, awaiting results
scored                 → Fraud results received, Claims User decides investigation
pending_assignment     → Sent to investigation, routing algorithm finding investigator
assigned               → Investigator notified, awaiting accept/reject
under_investigation    → Investigator accepted and working the case
on_hold                → Investigator put case on hold (back to Claims User)
pending_orbit_report   → Findings uploaded, awaiting Orbit AI report
pending_decision       → Orbit report received (or not investigated), Claims User decides
closed_approved        → Approved, handed to Payments team
closed_repudiated      → Repudiated, closed
escalated              → Documents not received within TAT, escalated without report
```

## State Transition Diagram

```
created
  → processing                    [auto, on case creation]

processing
  → consistency_check             [auto, pipeline stage complete]
  → processing                    [auto, pipeline retry]

consistency_check
  → pending_review                [auto, when consistency check + extraction done]

pending_review
  → pending_scoring               [Claims User submits for scoring, mandatory docs met]

pending_scoring
  → scored                        [auto, fraud model returns results]

scored
  → pending_assignment            [Claims User decides: investigate]
  → pending_decision              [Claims User decides: normal processing, skip investigation]

pending_assignment
  → assigned                      [auto, routing algorithm assigns investigator]

assigned
  → under_investigation           [Investigator accepts]
  → pending_assignment            [Investigator rejects → re-route]

under_investigation
  → on_hold                       [Investigator puts on hold]
  → pending_orbit_report          [Investigator uploads findings]
  → escalated                     [TAT expired, documents not received]

on_hold
  → under_investigation           [Claims User resumes]
  → pending_review                [Claims User needs to re-review]

pending_orbit_report
  → pending_decision              [auto, Orbit report received]

pending_decision
  → closed_approved               [Claims User approves]
  → closed_repudiated             [Claims User repudiates]

escalated
  → closed_approved               [Claims User: genuine, keep open and re-request → eventually approve]
  → closed_repudiated             [Claims User: not genuine, repudiate]

closed_approved                   [terminal state]
closed_repudiated                 [terminal state]
```

## TAT Clock Rules

### Clock Types
- **Cashless:** 2 working hours from case creation
- **Reimbursement:** 10–12 working days from case creation

### Working-Day Awareness
- TAT clock ticks only during working hours (to be confirmed with Zuno: likely 9 AM – 6 PM IST, Mon–Sat)
- Public holidays excluded (holiday calendar source: TBD — open item from BRD)
- Weekend handling: Saturday may be a working day for some TPAs (confirm)

### Clock Start
- Starts when the case reaches `pending_review` status (after pipeline processing)
- The claim type (cashless / reimbursement) determines which clock

### Clock Pause
- Pauses when status = `on_hold`
- Pauses when status = `escalated` and Claims User decides "genuine, keep open"

### Clock Resume
- Resumes when case leaves `on_hold` → back to `under_investigation`

### Clock Stop
- Stops when case reaches any `closed_*` status
- The final outcome records the total elapsed TAT across all stages

### Over-TAT Handling
- When remaining TAT < 25%: case highlighted as "at risk" in queue and dashboard
- When TAT = 0: case marked as "over TAT", escalation notification sent
- Over-TAT cases appear with a red indicator in all views

### TAT Display
- Cashless: show as "X h Y min left" or "X h Y min over"
- Reimbursement: show as "Day X of 10-12" or "X days over"

## Audit Events

Every state transition creates an audit event:

```json
{
  "id": "uuid",
  "case_id": "uuid",
  "event_type": "status_change | field_update | assignment | decision | ...",
  "actor_id": "uuid | system",
  "actor_type": "claims_user | investigator | admin | system | pipeline",
  "old_value": "previous_status",
  "new_value": "new_status",
  "details": "optional context",
  "timestamp": "ISO 8601"
}
```

Audit events are immutable — never updated or deleted. Used for the case timeline view.

## Waiting-On Logic

Each status implies who the case is "waiting on" (displayed in the queue):

- `processing` → System
- `consistency_check`, `pending_review`, `scored` → Claims User
- `pending_scoring`, `pending_orbit_report` → System (model)
- `pending_assignment`, `assigned` → Investigator
- `under_investigation` → Investigator
- `on_hold` → Claims User
- `pending_decision` → Claims User
- `escalated` → Claims User
