#!/usr/bin/env python3
"""Make flightplan/sample-data.json: a FICTIONAL company in the shape fp_state() returns.

Every number, account and name here is invented. Real categories, account lines and figures live only in the
database (loaded from the income statements), never in this repository.

    python3 flightplan/tools/make_sample.py > flightplan/sample-data.json
"""
import datetime as dt
import json
import math

# code, name, side, kind, owner, 2025, 2026 full year, 2027 plan, seasonality, formula   ($ thousands, fictional)
CATS = [
    ('T-DIG', 'Digital subscriptions', 'thrust', 'engine', 'Kea', 3350, 3420, 3560, 'dig', 'Subscribers × net rate'),
    ('T-HD', 'Print subscriptions (home delivery & mail)', 'thrust', 'engine', 'Kea', 1640, 1500, 1360, 'rev', 'Subscribers × net rate; losses per quarter'),
    ('T-LEGAL', 'Legal notices', 'thrust', 'engine', 'Kea', 1040, 1060, 1020, 'rev', 'Trend × seasonality; even-year lift'),
    ('T-DAD', 'Digital advertising', 'thrust', 'engine', 'Kea', 860, 880, 905, 'rev', 'Trend × seasonality'),
    ('T-PAD', 'Print display advertising', 'thrust', 'engine', 'Kea', 520, 470, 430, 'rev', 'Trend × seasonality'),
    ('T-ELV', 'Elevate (marketing services)', 'thrust', 'lever', 'Kea', 430, 455, 520, 'rev', 'Clients × monthly fee; lever: sellers on staff'),
    ('T-OBIT', 'Obituaries', 'thrust', 'engine', 'Kea', 355, 340, 330, 'rev', 'Count × average price'),
    ('T-CP', 'Commercial printing', 'thrust', 'engine', 'Kea', 0, 60, 310, 'flat', 'Run-rate since the September 2026 switch'),
    ('T-DON', 'Donations & memberships', 'thrust', 'engine', 'Ruth', 150, 170, 185, 'flat', 'Donors × average gift × retention'),
    ('T-OTH', 'Single copy, classifieds & other', 'thrust', 'engine', 'Kea', 380, 350, 315, 'rev', 'Trend'),
    ('B-POL', 'Political', 'thrust', 'booster', 'Kea', 150, 350, 150, 'pol', 'Election calendar'),
    ('B-SPEC', 'Special print products', 'thrust', 'booster', 'Kea', 350, 350, 340, 'spec', 'Named products by month'),
    ('B-PHIL', 'Grants, gifts & licensing', 'thrust', 'booster', 'Ruth', 60, 105, 90, 'flat', 'Named grants and gifts'),
    ('B-EVENTS', 'Events', 'both', 'booster', 'Kea', (760, 470), (750, 450), (780, 470), 'evt', 'Each event: tickets, booths, sponsors; venue, food, promotion'),
    ('X-TRADE', 'Trade (barter, non-cash)', 'both', 'noncash', 'Angela', (380, 380), (280, 280), (280, 280), 'flat', 'Revenue = expense; no cash'),
    ('D-PAY', 'Payroll', 'drag', 'engine', 'Angela', 3900, 3860, 4050, 'flat', 'Roster × rate + dated raises + open positions'),
    ('D-BEN', 'Benefits & payroll taxes', 'drag', 'engine', 'Angela', 900, 850, 905, 'ben', 'Per head; renewal on Oct 1'),
    ('D-TECH', 'Technology & software', 'drag', 'engine', 'Angela', 760, 830, 800, 'flat', 'Contracts by term'),
    ('D-PROF', 'Professional services', 'drag', 'engine', 'Angela', 770, 760, 700, 'flat', 'Retainers + trend'),
    ('D-PROD', 'Production plant', 'drag', 'engine', 'Kea', 290, 290, 300, 'flat', 'Pages × run'),
    ('D-DIST', 'Distribution & delivery', 'drag', 'engine', 'Kea', 340, 325, 310, 'flat', 'Copies × per-piece rates'),
    ('D-OPS', 'Content, occupancy & other', 'drag', 'engine', 'Angela', 1660, 1660, 1685, 'flat', 'Contracts, leases, trend'),
    ('B-ONE', 'Legal, conferences, printing, hiring', 'drag', 'booster', 'Angela', 420, 280, 205, 'flat', 'Named items'),
    ('N-DA', 'Depreciation & amortization', 'below', 'engine', 'Angela', 295, 280, 275, 'flat', 'Asset schedule'),
]
SEASON = {'flat': [.25, .25, .25, .25], 'rev': [.24, .26, .24, .26], 'pol': [.12, .18, .30, .40], 'spec': [.05, .40, .20, .35],
          'evt': [.30, .30, .10, .30], 'ben': [.24, .24, .24, .28], 'dig': [.245, .245, .25, .26]}
LAST = (2026, 10)            # actuals through October 2026 (period 10)
MONTHLY_FROM = 2027          # 5-4-4 periods through 2026, calendar months from 2027


def fy_start(y):
    d = dt.date(y, 1, 1)
    return d - dt.timedelta(days=d.weekday())


def period_days(y, p):
    if y >= MONTHLY_FROM:
        return (dt.date(y + (p == 12), p % 12 + 1, 1) - dt.date(y, p, 1)).days
    days = [35, 28, 28] * 4
    if (fy_start(y + 1) - fy_start(y)).days == 371:
        days[11] = 35
    return days[p - 1]


def noise(*k):
    h = math.sin(sum((i + 1) * 97.13 * hash_str(str(x)) for i, x in enumerate(k))) * 43758.5453
    return (h - math.floor(h)) * 2 - 1


def hash_str(s):
    v = 0
    for ch in s:
        v = (v * 31 + ord(ch)) % 1000003
    return v / 1000003


def monthly(total, season, y, code, wiggle=.03):
    """Spread an annual total over 12 periods: quarter shares × days within the quarter, with a little noise."""
    q = SEASON[season]
    out = []
    for p in range(1, 13):
        qi = (p - 1) // 3
        qdays = sum(period_days(y, qi * 3 + i + 1) for i in range(3))
        out.append(total * q[qi] * period_days(y, p) / qdays * (1 + wiggle * noise(code, y, p)))
    return out


def years_for(c):
    v25, v26, v27 = c[5], c[6], c[7]
    return v25, v26, v27


def main():
    categories, lines, actuals, values, boosters, log = [], [], [], [], [], []
    truth = {}   # (code, part) -> {(y, p): amount in dollars} including 2027 "truth" used to fake past flight plans
    for i, c in enumerate(CATS):
        code, name, side, kind, owner = c[:5]
        categories.append({'code': code, 'name': name, 'side': side, 'kind': kind, 'owner': owner, 'what': '',
                           'formula': c[9], 'sort': i + 1, 'active': True})
        parts = {'thrust': ['rev'], 'drag': ['exp'], 'below': ['exp'], 'both': ['rev', 'exp']}[side]
        for pi_, part in enumerate(parts):
            v25, v26, v27 = [(x[pi_] if isinstance(x, tuple) else x) for x in years_for(c)]
            ratio = (v25 / v26) if v26 else 1
            v24 = v25 * min(1.15, max(.85, ratio)) if v25 else 0
            season = c[8]
            series = {}
            for y, tot in ((2024, v24 if code != 'B-POL' else 300), (2025, v25), (2026, v26), (2027, v27)):
                s = season
                if code == 'B-POL' and y in (2025, 2027):
                    s = 'flat'
                m = monthly(tot * 1000, s, y, code + part)
                if code == 'T-CP' and y == 2026:            # course change: commercial printing starts in September
                    m = [0] * 8 + [26000 * period_days(2026, 9) / 30.4, 26000 * period_days(2026, 10) / 30.4] + [26000 * period_days(2026, p) / 30.4 for p in (11, 12)]
                for p in range(1, 13):
                    series[(y, p)] = m[p - 1]
            truth[(code, part)] = series
            # fictional account lines (one or two per category side)
            n = 2 if kind in ('engine', 'lever') and side != 'below' else 1
            accts = []
            for k in range(n):
                acct = f"{(4 if part == 'rev' else 6)}{i + 1:02d}{k}0"
                dept = f"Sample dept {i + 1:02d}"
                lines.append([dept, acct, f"{name} – sample line {k + 1}", 'SAMPLE', part, code, 0])
                accts.append(len(lines) - 1)
            ttm = 0
            for y in (2024, 2025, 2026):
                for p in range(1, 13):
                    act = series[(y, p)] if (y, p) <= LAST else None
                    tilt = ([0, .004, .01, .016] if part == 'rev' else [0, 0, -.002, -.004])[(p - 1) // 3]
                    bud = series[(y, p)] * (1 + tilt) if y >= 2025 else None
                    if code == 'T-CP' and y == 2026:
                        bud = 0 if p < 9 else 22000 * period_days(y, p) / 30.4
                    if act is None and bud is None:
                        continue
                    actuals.append([code, part, y, p, period_days(y, p), round(act, 2) if act is not None else None,
                                    round(bud, 2) if bud is not None else None])
                    if act is not None and y * 12 + p > LAST[0] * 12 + LAST[1] - 12:
                        ttm += act
            for k, li in enumerate(accts):
                lines[li][6] = round(ttm * ((.7 if k == 0 else .3) if len(accts) == 2 else 1), 2)

    # three locked 2026 flight plans: actuals to the lock, then the truth tilted by optimism that grows with distance
    locks = [(2, '2026-Q1', 'Q1 2026 flight plan', '2026-03-14T18:00:00Z', 2, (2026, 12)),
             (3, '2026-Q2', 'Q2 2026 flight plan', '2026-06-13T18:00:00Z', 5, (2027, 5)),
             (4, '2026-Q3', 'Q3 2026 flight plan', '2026-09-12T18:00:00Z', 8, (2027, 12))]
    versions = [{'id': 1, 'kind': 'draft', 'label': 'Current plan', 'session': '', 'year': None, 'locked_at': None, 'briefing': '', 'boosters': []}]
    for vid, sess, label, at, thru, end in locks:
        versions.append({'id': vid, 'kind': 'flight_plan', 'label': label, 'session': sess, 'year': None, 'locked_at': at,
                         'briefing': f'{label}: illustrative briefing (sample data).', 'boosters': []})
        for (code, part), series in truth.items():
            for (y, p), amt in series.items():
                if not ((2026, 1) <= (y, p) <= end):
                    continue
                h = (y * 12 + p) - (2026 * 12 + thru)
                if h <= 0:
                    v = amt
                else:
                    v = amt * (1 + (.0015 if part == 'rev' else -.0005) * h)
                values.append([vid, code, part, y, p, round(v, 2)])

    # the current plan: a few entries made by hand (everything else follows each engine's trend)
    for p in range(1, 13):
        g = 1.03 ** max(0, p - 3)
        values.append([1, 'T-DIG', 'rev', 2027, p, round(truth[('T-DIG', 'rev')][(2027, p)] * (.99 if p < 4 else 1.0 + .004 * (p - 3)), 2)])
        values.append([1, 'T-CP', 'rev', 2027, p, round(26000 * period_days(2027, p) / 30.4, 2)])
        if p >= 10:
            values.append([1, 'D-BEN', 'exp', 2027, p, round(truth[('D-BEN', 'exp')][(2027, p)] * 1.09, 2)])

    # boosters (fictional), m = months after October 2026
    def ym(m):
        k = 2026 * 12 + 10 + m
        return k // 12, k % 12 + 1
    B = [
        (1, 'Holiday gift guide', 'B-SPEC', 'contracted', 'rev', 'Kea', [['Ad pages', 38, 2500]], 'Same advertisers as last year; 30 pages already sold.'),
        (2, 'Annual audit', 'B-ONE', 'contracted', 'exp', 'Angela', [['Audit fee', 1, 45000]], 'Engagement letter signed.'),
        (3, 'Winter speaker series costs', 'B-EVENTS', 'planned', 'exp', 'Kea', [['Venue & speakers', 1, 15000]], ''),
        (4, 'Corporate legal retainer', 'B-ONE', 'committed', 'exp', 'Angela', [['Quarterly retainer', 4, 10000]], 'Back to the normal level after negotiations.'),
        (5, 'Spring dining guide', 'B-SPEC', 'committed', 'rev', 'Kea', [['Ad pages', 16, 2500]], 'New this year; 9 pages sold.'),
        (6, 'Readers’ choice costs', 'B-EVENTS', 'committed', 'exp', 'Kea', [['Venue, food, awards', 1, 30000]], ''),
        (7, 'Two newsroom hires: recruiting', 'B-ONE', 'planned', 'exp', 'Vicky', [['Search & relocation', 2, 6000]], 'Open positions from April.'),
        (8, 'Business summit costs', 'B-EVENTS', 'planned', 'exp', 'Kea', [['Venue & production', 1, 45000]], ''),
        (11, 'Ballot measures', 'B-POL', 'idea', 'rev', 'Kea', [['Issue campaigns (estimate)', 1, 60000]], 'Two measures likely on the ballot.'),
        (12, 'Fall trade show costs', 'B-EVENTS', 'planned', 'exp', 'Kea', [['Venue & promotion', 1, 40000]], ''),
        (3, 'Winter speaker series', 'B-EVENTS', 'planned', 'rev', 'Kea', [['Tickets', 800, 35], ['Sponsorships', 4, 5000]], 'Two of four sponsors returning.'),
        (4, 'Spring home show', 'B-EVENTS', 'committed', 'rev', 'Kea', [['Booths', 85, 1000], ['Sponsorships', 5, 7000]], 'Venue booked.'),
        (4, 'Spring home show costs', 'B-EVENTS', 'committed', 'exp', 'Kea', [['Venue', 1, 38000], ['Promotion & production', 1, 24000]], 'Venue contract signed.'),
        (5, 'Local foundation grant', 'B-PHIL', 'idea', 'rev', 'Ruth', [['Grant', 1, 50000]], 'Letter of inquiry accepted; proposal due in February.'),
        (6, 'Readers’ choice awards', 'B-EVENTS', 'committed', 'rev', 'Kea', [['Sponsorships', 6, 7500], ['Tickets', 500, 50]], 'Annual; same format as last year.'),
        (6, 'Annual guide', 'B-SPEC', 'contracted', 'rev', 'Kea', [['Ad pages', 44, 2500]], 'Multi-year contracts cover 35 pages.'),
        (7, 'Investigations conference', 'B-ONE', 'planned', 'exp', 'Vicky', [['Registrations', 3, 1500], ['Travel', 3, 1500]], 'Three reporters.'),
        (8, 'Business summit', 'B-EVENTS', 'planned', 'rev', 'Kea', [['Tickets', 600, 75], ['Sponsorships', 5, 10000]], 'Moves from June to August.'),
        (9, 'Visitor guide', 'B-SPEC', 'committed', 'rev', 'Kea', [['Ad pages', 30, 2500]], ''),
        (10, 'Municipal election', 'B-POL', 'planned', 'rev', 'Kea', [['Campaign buys (estimate)', 1, 110000]], 'Off-year; based on the last off-year.'),
        (12, 'Fall trade show', 'B-EVENTS', 'planned', 'rev', 'Kea', [['Booths', 70, 1000], ['Sponsorships', 3, 5000]], ''),
        (13, 'Holiday products', 'B-SPEC', 'planned', 'rev', 'Kea', [['Ad pages', 56, 2500]], ''),
        (14, 'Year-end giving campaign', 'B-PHIL', 'idea', 'rev', 'Ruth', [['Gifts', 350, 100]], 'First year of a campaign.'),
    ]
    for i, (m, name, cat, conf, part, owner, drivers, basis) in enumerate(B):
        y, p = ym(m)
        boosters.append({'id': i + 1, 'category': cat, 'name': name, 'year': y, 'period': p, 'part': part, 'owner': owner,
                         'confidence': conf, 'drivers': drivers, 'basis': basis, 'active': True})

    L = [
        ('2026-11-22T17:00:00Z', 'Angela', 'pl-load', None, 'October income statement loaded', 'actual', 'Sample file', None, '', '2026-Q4'),
        ('2026-11-22T16:00:00Z', 'Angela', 'pre-flight', 'D-BEN', 'Health premiums +9% at the Oct 1, 2027 renewal', 'estimate', 'Broker’s early range 7–11%.', 60, 'Last three renewals: +6%, +12%, +8%', '2026-Q4'),
        ('2026-11-21T16:00:00Z', 'Kea', 'booster', 'B-POL', 'Political $150k in 2027 (off-year level)', 'actual', 'Last off-year actual.', 80, '', '2026-Q4'),
        ('2026-11-20T16:00:00Z', 'Kea', 'pre-flight', 'T-ELV', 'Sales staffing: 2 sellers from March (now 1)', 'target', 'Open position posted; hire assumed by March 1.', 50, 'Depends on a hire', '2026-Q4'),
        ('2026-11-18T17:00:00Z', 'Kea', 'pre-flight', 'T-DIG', 'Net rate +3% per month, Apr–Dec 2027', 'estimate', 'New offer-optimization software from April; vendor customers saw 2–4% a month.', 60, 'Trend: +0.4% a month', '2026-Q4'),
        ('2026-11-18T16:00:00Z', 'Kea', 'suggestion', 'T-DIG', 'Subscribers −0.6% per month, all of 2027', 'suggestion', 'Same pace as the last 8 quarters.', 80, 'On trend', '2026-Q4'),
        ('2026-10-21T16:00:00Z', 'Kea', 'suggestion', 'T-ELV', 'Elevate: second seller moved from January to March 2027', 'suggestion', 'No candidate yet; the revenue lever moves out with the hire.', 60, 'Lever', '2026-Q4'),
        ('2026-10-18T16:00:00Z', 'Angela', 'pl-load', 'T-CP', 'Commercial printing $26k a month', 'actual', 'Run-rate since the September switch.', 60, 'Course change', '2026-Q4'),
        ('2026-09-12T16:00:00Z', 'Kea', 'pre-flight', 'T-ELV', 'Elevate: 2 sellers from January 2027', 'target', 'Hire planned for Q4 2026.', 50, 'Lever', '2026-Q3'),
        ('2026-09-11T16:00:00Z', 'Angela', 'pre-flight', 'T-CP', 'Commercial printing starts September (moved from July)', 'estimate', 'Press contract signed Aug 30.', 80, 'Course change', '2026-Q3'),
        ('2026-08-14T16:00:00Z', 'Angela', 'pre-flight', 'B-ONE', 'Corporate legal $40k per quarter', 'estimate', 'Negotiations ongoing.', 80, '', '2026-Q3'),
        ('2026-06-12T16:00:00Z', 'Kea', 'pre-flight', 'T-ELV', 'Elevate revenue +12% for the second half of 2026', 'target', 'Two new agency clients signed in May.', 60, 'Above trend: basis given', '2026-Q2'),
        ('2026-06-10T16:00:00Z', 'Kea', 'booster', 'B-EVENTS', 'Spring home show closed at 82 booths (budget 94)', 'actual', 'Final count from the show office.', 95, '', '2026-Q2'),
        ('2026-05-19T16:00:00Z', 'Vicky', 'suggestion', 'D-PAY', 'Newsroom overtime +$4k a month during the legislative session', 'suggestion', 'Same pattern as last year.', 80, 'On trend', '2026-Q2'),
        ('2026-03-13T16:00:00Z', 'Angela', 'pre-flight', 'D-OPS', 'Elevate costs: one contractor added from April', 'estimate', 'Needed for the two new agency clients.', 80, '', '2026-Q1'),
        ('2026-03-12T16:00:00Z', 'Kea', 'pre-flight', 'B-POL', 'Spring primary political $40k (budget $55k)', 'estimate', 'Fewer contested races than budgeted.', 60, '', '2026-Q1'),
    ]
    for i, (at, who, via, cat, what, src, basis, conf, flag, sess) in enumerate(L):
        log.append({'id': len(L) - i, 'at': at, 'who': who, 'via': via, 'category': cat, 'what': what, 'source': src,
                    'basis': basis, 'confidence': conf, 'flag': flag, 'supersedes': None, 'session': sess})

    state = {
        'sample': True, 'role': 'admin',
        'settings': {'session': '2026-Q4', 'actuals_through_year': LAST[0], 'actuals_through': LAST[1], 'categories_locked_at': None},
        'categories': categories, 'lines': lines, 'actuals': actuals, 'versions': versions, 'values': values,
        'boosters': boosters, 'log': log, 'suggestions': [],
    }
    print(json.dumps(state, separators=(',', ':')))


if __name__ == '__main__':
    main()
