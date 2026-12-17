# First-Repo: notes for Codex

Finance tools for a newspaper: **Radar** (`radar/`, a weekly 13-week cash forecast dashboard with a
Supabase backend in `radar/supabase/`) and **Flight Plan** (`flightplan/`, a rolling budget). Each is built
into a single HTML file by its `build.py`. Read each folder's `README.md` for details.

You review code here; Claude Code and the owner write it. Report problems, don't fix them, unless a
person asks you to.

## Review guidelines

These apply to every review of this repository, on a pull request or in the weekly audit.

- Flag only problems that matter: security holes, wrong results, lost or corrupted data, crashes,
  unhandled failures, and important logic with no test. Every comment names the file and line and says
  how it goes wrong.
- Do not comment on formatting, naming, style or personal preference.
- Treat as serious: secrets or API keys in code, logs or commits; missing auth checks; user input reaching
  SQL, shell commands or HTML unescaped; personal data sent anywhere new.
- Most of this code is written by an AI coding agent (Claude). Watch for its typical slips: code that looks
  finished but is never called, the same logic written twice and drifting apart, errors caught and silently
  ignored, and tests that pass without checking anything.
- Be brief. If nothing is wrong, say so.

## What matters most in this project

- This repository is **public**. Real financial data, bank details, names or emails must never be committed
  (see `.gitignore`); sample data must be made up. Flag anything that looks real.
- Supabase: row-level security on every table, no service-role key in browser code, SQL functions that
  run as `security definer` check who is calling.
- Money math: rounding, sign errors (deposits vs. payments), and fiscal-calendar edge cases (5-4-4 periods,
  53-week years).
- Generated HTML: data inserted into the page must be escaped.

## Ignore

- Generated output files and sample data values.
- The single-file HTML structure: it is on purpose.
