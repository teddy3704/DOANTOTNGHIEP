"""27/11 — Tính cổng C5 (nhóm theo phạm vi giảng viên) và C10 (lượt làm câu hỏi khớp quiz_attempts). CHỈ ĐỌC, chỉ số đếm.
Biến môi trường: DLU_DATA_27_11, DLU_PSQL, PGHOST/PGPORT/PGUSER. Tham số: login các giảng viên thử (vd. ngaptt thanglq ...).
Login chỉ dùng để tra userid trong CSDL; không in login/tên — mỗi giảng viên được đánh số GV1, GV2…
"""
import csv
import os
import subprocess
import sys

csv.field_size_limit(10**9)
PSQL = os.environ['DLU_PSQL']
DATA = os.environ['DLU_DATA_27_11']
DB = 'lms_mobile_group_real_v4'


def q(sql, *params):
    args = [PSQL, '-d', DB, '-At', '-F', '|', '-v', 'ON_ERROR_STOP=1']
    for i, p in enumerate(params):
        args += ['-v', f'p{i}={p}']
    r = subprocess.run(args + ['-c', sql] if not params else args, input=None if not params else sql,
                       capture_output=True, text=True, encoding='utf-8')
    if r.returncode != 0:
        sys.exit('psql lỗi')
    return [l.split('|') for l in r.stdout.strip().splitlines() if l]


print('== C5: theo giảng viên thử — học phần có nhóm trong phạm vi, và học phần có ≥ 50% SV thuộc nhóm')
for i, login in enumerate(sys.argv[1:], 1):
    rows = q("""
        WITH t AS (SELECT id FROM lms."user" WHERE username = :'p0'),
        c AS (SELECT DISTINCT a.courseid FROM derived.teaching_assignments a JOIN t ON a.teacherid = t.id),
        gc AS (SELECT DISTINCT courseid FROM moodle_ext.groups WHERE courseid IN (SELECT courseid FROM c)),
        m AS (SELECT DISTINCT g.courseid, gm.userid FROM moodle_ext.groups_members gm JOIN moodle_ext.groups g ON g.id = gm.groupid),
        per AS (SELECT r.courseid, count(*) AS n, count(m.userid) AS in_group FROM derived.class_roster r
                LEFT JOIN m ON m.courseid = r.courseid AND m.userid = r.userid
                WHERE r.courseid IN (SELECT courseid FROM gc) GROUP BY r.courseid)
        SELECT (SELECT count(*) FROM c), (SELECT count(*) FROM gc), count(*) FILTER (WHERE in_group >= 0.5 * n),
               COALESCE(max(round(100.0 * in_group / NULLIF(n, 0), 1)), 0)
        FROM per;
        """, login)
    print(f'GV{i}: lớp trong phạm vi | có nhóm | ≥50% SV có nhóm | tỷ lệ cao nhất (%) = {"|".join(rows[0]) if rows else "-"}')

print('== C10: question_attempts.questionusageid khớp lms.quiz_attempts.uniqueid')
uniq = {r[0]: r[1] for r in q('SELECT uniqueid, quiz FROM lms.quiz_attempts')}
usage, total = set(), 0
with open(os.path.join(DATA, 'dlu_question_attempts.csv'), encoding='utf-8-sig', newline='') as f:
    for r in csv.reader(f):
        total += 1
        usage.add(r[1])
matched = [u for u in usage if u in uniq]
print(f'dòng question_attempts: {total:,}; lượt làm bài (questionusageid khác nhau): {len(usage):,}; '
      f'khớp quiz_attempts: {len(matched):,} ({100.0 * len(matched) / max(1, len(usage)):.1f}%); '
      f'số bài kiểm tra khớp: {len({uniq[u] for u in matched}):,}')
