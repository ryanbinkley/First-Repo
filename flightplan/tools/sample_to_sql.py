#!/usr/bin/env python3
"""Turn flightplan/sample-data.json (fictional) into SQL for a TEST database, to check that fp_state() returns
what the app expects. Never run this against the real project: it inserts invented figures.

    python3 flightplan/tools/sample_to_sql.py flightplan/sample-data.json > sample.sql
"""
import json
import sys


def q(v):
    if v is None:
        return "null"
    if isinstance(v, (int, float)):
        return repr(v)
    return "'" + str(v).replace("'", "''") + "'"


def main(path):
    s = json.load(open(path))
    out = ["set session_replication_role = default;", "select set_config('app.via', 'sql', false);"]
    for c in s["categories"]:
        out.append(f"insert into public.fp_categories (code, name, side, kind, owner, what, formula, sort) values ({q(c['code'])}, {q(c['name'])}, {q(c['side'])}, {q(c['kind'])}, {q(c['owner'])}, {q(c.get('what', ''))}, {q(c['formula'])}, {c['sort']});")
    first = {}
    for dept, acct, name, pub, part, cat, ttm in s["lines"]:
        out.append(f"insert into public.fp_lines (dept, account, name, pub, part, category) values ({q(dept)}, {q(acct)}, {q(name)}, {q(pub)}, {q(part)}, {q(cat)});")
        first.setdefault((cat, part), (dept, acct))
    for cat, part, y, p, d, act, bud in s["actuals"]:
        dept, acct = first[(cat, part)]
        out.append(f"insert into public.fp_actuals (year, period, days, dept, account, act, bud) values ({y}, {p}, {d}, {q(dept)}, {q(acct)}, {q(act)}, {q(bud)});")
    st = s["settings"]
    out.append(f"update public.fp_settings set session = {q(st['session'])}, actuals_through_year = {st['actuals_through_year']}, actuals_through = {st['actuals_through']};")
    out.append("select set_config('app.fp_locking', 'on', false);")
    for v in s["versions"]:
        if v["kind"] == "draft":
            continue
        out.append(f"insert into public.fp_versions (id, kind, label, session, year, locked_at, briefing) overriding system value values ({v['id']}, {q(v['kind'])}, {q(v['label'])}, {q(v['session'])}, {q(v['year'])}, {q(v['locked_at'])}, {q(v['briefing'])});")
    out.append("select setval(pg_get_serial_sequence('public.fp_versions', 'id'), (select max(id) from public.fp_versions));")
    draft = "(select id from public.fp_versions where kind = 'draft')"
    for vid, cat, part, y, p, amt in s["values"]:
        ver = draft if vid == 1 else str(vid)
        out.append(f"insert into public.fp_values (version_id, category, part, year, period, amount) values ({ver}, {q(cat)}, {q(part)}, {y}, {p}, {amt});")
    out.append("select set_config('app.fp_locking', 'off', false);")
    for b in s["boosters"]:
        out.append(f"insert into public.fp_boosters (category, name, year, period, part, owner, confidence, drivers, basis) values ({q(b['category'])}, {q(b['name'])}, {b['year']}, {b['period']}, {q(b['part'])}, {q(b['owner'])}, {q(b['confidence'])}, {q(json.dumps(b['drivers']))}, {q(b['basis'])});")
    for e in reversed(s["log"]):
        out.append(f"insert into public.fp_log (at, who, via, category, what, source, basis, confidence, flag, session) values ({q(e['at'])}, {q(e['who'])}, {q(e['via'])}, {q(e['category'])}, {q(e['what'])}, {q(e['source'])}, {q(e['basis'])}, {q(e['confidence'])}, {q(e['flag'])}, {q(e['session'])});")
    print("\n".join(out))


if __name__ == "__main__":
    main(sys.argv[1])
