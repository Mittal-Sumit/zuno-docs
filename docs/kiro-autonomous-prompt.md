# Single Prompt — Copy-paste this into Kiro

```
You are working autonomously on a claims investigation platform.
Read tasks/autonomous-sprint.md for the complete task list (64 tasks).

Work through every task in order (Task 1 through Task 64). For each task:

1. Read the task description and all referenced spec files in specs/ and schemas/
2. Read .kiro/ files for project conventions and coding standards
3. Implement the code — create or update the files listed in the task
4. Verify the app has no import or build errors
5. Stage only the files for this task: git add <specific files>
6. Git commit with the EXACT commit message given in the task
7. Mark the task as [DONE] in tasks/autonomous-sprint.md
8. Move to the next task immediately — do not wait for approval

Important rules:
- Do NOT stop to ask questions. Use reasonable assumptions and sample data.
- Do NOT skip tasks. Complete them in order.
- Each git commit must contain ONLY that task's changes.
- JavaScript for frontend — all files are .jsx or .js. NO TypeScript. No .tsx or .ts files.
- Python 3.12 for backend. Pydantic v2. SQLAlchemy 2.0 async with asyncpg.
- All API responses: { "data": ..., "meta": { "request_id": "uuid", "timestamp": "ISO-8601" } }
- Primary color: teal (#0D9488), hover: #0F766E
- Sidebar: dark charcoal (#1E293B)
- Status badges: Draft=gray, Processing=blue, In Progress=teal, On Hold=amber, Over TAT=red, Approved=green, Repudiated=red
- Indian number formatting for amounts (₹1,86,400 not ₹186,400)
- All IDs: UUID v4. Display IDs: PA-YYYY-NNNNN format.
- Use lucide-react for icons in the frontend.
- Use PropTypes for component prop validation (not TypeScript interfaces).
- Commit format: git add <files> && git commit -m "feat(WX): ..." or "test(WX): ..." or "docs(WX): ..."
- Do NOT use git add -A. Stage only the files relevant to the current task.
- The .gitignore is already set up — do not commit node_modules, __pycache__, .env, etc.

Start now with Task 1.
```
