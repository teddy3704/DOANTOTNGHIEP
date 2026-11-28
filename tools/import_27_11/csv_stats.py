"""27/11 — Số đếm từ các tệp CSV KHÔNG nạp vào v4 (sessions, groupings) và phần đầu email (chỉ đếm, không in giá trị).
Biến môi trường: DLU_DATA_27_11, DLU_PSQL, PGHOST/PGPORT/PGUSER.
"""
import csv
import os
import re
import subprocess
import datetime

csv.field_size_limit(10**9)
DATA = os.environ['DLU_DATA_27_11']
PSQL = os.environ['DLU_PSQL']


def q(sql):
    r = subprocess.run([PSQL, '-d', 'lms_mobile_group_real_v4', '-At', '-c', sql], capture_output=True, text=True, encoding='utf-8')
    return [l for l in r.stdout.split() if l]


def rows(name):
    with open(os.path.join(DATA, name), encoding='utf-8-sig', newline='') as f:
        yield from csv.reader(f)


enrolled = set(q('SELECT DISTINCT userid FROM realimport.student_enrolments EXCEPT SELECT userid FROM moodle_ext.excluded_users'))
cntt = set(q('SELECT id FROM lms.course'))
seven = re.compile(r'\d{7}')
n = with7 = 0
for i, r in enumerate(rows('dlu_user.csv')):
    if len(r) < 8 or r[0] not in enrolled:
        continue
    n += 1
    local = r[7].split('@', 1)[0]
    if seven.search(local):
        with7 += 1
print(f'Email: SV ghi danh CNTT có trong dlu_user = {n:,}; phần trước @ chứa 7 chữ số liên tiếp = {with7:,}')

g_courses = {r[1] for r in rows('dlu_groupings.csv')}
print(f'Groupings: {sum(1 for _ in rows("dlu_groupings.csv")):,} dòng, {len(g_courses):,} học phần, thuộc CNTT (lms.course) = {len(g_courses & cntt)}')

s_users, s_min, s_max, s_n = set(), None, None, 0
for r in rows('dlu_sessions.csv'):
    s_n += 1
    s_users.add(r[2])
    t = int(r[3]) if r[3].isdigit() else None
    if t:
        s_min = t if s_min is None else min(s_min, t)
        s_max = t if s_max is None else max(s_max, t)
tz = datetime.timezone(datetime.timedelta(hours=7))
fmt = lambda t: datetime.datetime.fromtimestamp(t, tz).strftime('%d/%m/%Y %H:%M') if t else '-'
print(f'Sessions: {s_n:,} phiên, {len(s_users):,} người dùng, timecreated {fmt(s_min)} – {fmt(s_max)} (giờ VN)')
