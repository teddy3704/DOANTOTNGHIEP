"""27/11 — Nạp 13 tệp CSV (xuất LMS 12/11/2026) vào schema moodle_ext của lms_mobile_group_real_v4.

Chỉ các cột được phép (database/migrations/2026-11-27_moodle_ext.sql). Chạy nhiều lần cho cùng kết quả: xóa rồi nạp lại
các bảng moodle_ext trong MỘT giao dịch (DELETE, không TRUNCATE/DROP). Không in/ghi giá trị ô: báo cáo chỉ có số đếm.

Biến môi trường:
  DLU_DATA_27_11   thư mục 13 tệp CSV (bắt buộc)
  DLU_PSQL         đường dẫn psql.exe (bắt buộc)
  PGHOST/PGPORT/PGUSER (+ PGPASSFILE nếu cần) — kết nối; CSDL luôn là lms_mobile_group_real_v4
  DLU_STAGE_DIR    thư mục tệp trung gian (mặc định D:\\DLU-LMS\\RealData\\import-27-11); tệp bị xóa sau khi nạp
  DLU_REPORT_DIR   nơi ghi import-v4-report-<thời điểm>.txt (mặc định D:\\DLU-LMS\\RealData)
Dùng: python -I tools/import_27_11/import_v4.py
"""
import csv
import datetime
import os
import re
import subprocess
import sys

csv.field_size_limit(10**9)
DB = 'lms_mobile_group_real_v4'
INT_COLS_USER = [0, 2, 3, 4, 10, 11, 12, 14]
SESSION_RE = re.compile(r'sessionid\D{0,8}(\d+)')
CMID_RE = re.compile(r'[?&]id=(\d+)')

report = []


def log(msg):
    report.append(msg)
    print(msg)


def env(name, default=None, required=False):
    v = os.environ.get(name, default)
    if required and not v:
        sys.exit(f'Thiếu biến môi trường {name}.')
    return v


DATA = env('DLU_DATA_27_11', required=True)
PSQL = env('DLU_PSQL', required=True)
STAGE = env('DLU_STAGE_DIR', r'D:\DLU-LMS\RealData\import-27-11')
REPORT_DIR = env('DLU_REPORT_DIR', r'D:\DLU-LMS\RealData')


def psql(sql, *, quiet=True):
    args = [PSQL, '-d', DB, '-v', 'ON_ERROR_STOP=1', '-At', '-c', sql]
    if quiet:
        args.insert(1, '-q')
    r = subprocess.run(args, capture_output=True, text=True, encoding='utf-8')
    if r.returncode != 0:
        # psql errors never contain row values for our statements (COPY errors may quote a line: not printed).
        sys.exit(f'psql lỗi (mã {r.returncode}); xem nhật ký PostgreSQL.')
    return r.stdout.strip()


def is_int(v):
    return v != '' and (v[1:] if v[:1] == '-' else v).isdigit()


def cell(v):
    if v is None or v == '' or v == 'NULL':
        return r'\N'
    return v.replace('\\', '\\\\').replace('\t', '\\t').replace('\n', '\\n').replace('\r', '\\r')


def rows(name):
    with open(os.path.join(DATA, name), encoding='utf-8-sig', newline='') as f:
        yield from csv.reader(f)


def repair_user(row):
    """Bản ghi bị tách thừa trường (BOM + dấu ngoặc kép lạc): thử mọi cách ghép các trường liền kề để còn 15 trường
    mà các cột số đều là số nguyên. Chỉ chấp nhận khi có ĐÚNG một cách ghép."""
    extra = len(row) - 15
    if extra <= 0:
        return None
    cands = set()

    def rec(r, left):
        if left == 0:
            if len(r) == 15 and all(is_int(r[i]) for i in INT_COLS_USER):
                cands.add(tuple(r))
            return
        for i in range(len(r) - 1):
            rec(r[:i] + [r[i] + ',' + r[i + 1]] + r[i + 2:], left - 1)

    rec([c.strip('"') if i == 0 else c for i, c in enumerate(row)], extra)
    return list(next(iter(cands))) if len(cands) == 1 else None


def write(table, cols, out_rows):
    path = os.path.join(STAGE, f'{table}.tsv')
    n = 0
    with open(path, 'w', encoding='utf-8', newline='\n') as f:
        for r in out_rows:
            f.write('\t'.join(cell(v) for v in r) + '\n')
            n += 1
    return path, n


def main():
    os.makedirs(STAGE, exist_ok=True)
    log(f'Nạp moodle_ext vào {DB} lúc {datetime.datetime.now():%Y-%m-%d %H:%M:%S}')
    v3_users = set(int(x) for x in psql('SELECT id FROM lms."user"').split() if x)
    log(f'Người dùng có trong lms.user (v3): {len(v3_users):,}')

    plan = []  # (table, cols, path, n)

    # user_status: chỉ người dùng của v3.
    u_out, u_bad, u_fixed, u_skip = [], 0, 0, 0
    for i, r in enumerate(rows('dlu_user.csv')):
        if len(r) != 15:
            fixed = repair_user(r)
            if fixed is None:
                u_bad += 1
                log(f'dlu_user.csv: bản ghi #{i + 1} có {len(r)} trường, KHÔNG ghép được duy nhất → bỏ qua')
                continue
            log(f'dlu_user.csv: bản ghi #{i + 1} có {len(r)} trường → ghép lại thành 15 (cách ghép duy nhất)')
            r = fixed
            u_fixed += 1
        if not is_int(r[0]) or int(r[0]) not in v3_users:
            u_skip += 1
            continue
        u_out.append([r[0], r[1], r[2], r[3], r[5], r[8], r[9], r[10], r[11], r[12], r[14]])
    cols = 'id,auth,deleted,suspended,username,firstname,lastname,firstaccess,lastaccess,lastlogin,timecreated'
    plan.append(('user_status', cols, *write('user_status', cols, u_out)))
    log(f'dlu_user.csv: nạp {len(u_out):,} (người dùng v3), bỏ {u_skip:,} không có trong v3, ghép {u_fixed}, bỏ lỗi {u_bad}')

    # log: mọi cột trừ ip (19) và other (16); tách sessionid cho \mod_attendance\…
    def log_rows():
        for r in rows('dlu_logstore_standard_log.csv'):
            sid = None
            if r[1].startswith('\\mod_attendance\\'):
                m = SESSION_RE.search(r[16])
                sid = m.group(1) if m else None
            yield r[0:16] + [r[17], r[18], r[20], sid]
    cols = ('id,eventname,component,action,target,objecttable,objectid,crud,edulevel,contextid,contextlevel,'
            'contextinstanceid,userid,courseid,relateduserid,anonymous,timecreated,origin,realuserid,att_sessionid')
    plan.append(('log', cols, *write('log', cols, log_rows())))

    # notifications: siêu dữ liệu + cmid từ contexturl.
    def notif_rows():
        for r in rows('dlu_notifications.csv'):
            m = CMID_RE.search(r[10] or '')
            yield [r[0], r[1], r[2], r[8], r[9], r[12], r[13], m.group(1) if m else None]
    cols = 'id,useridfrom,useridto,component,eventtype,timeread,timecreated,cmid'
    plan.append(('notifications', cols, *write('notifications', cols, notif_rows())))

    # groups (8 cột: id, courseid, idnumber, name, description, descriptionformat, timecreated, timemodified).
    groups = [[r[0], r[1], r[3], r[6]] for r in rows('dlu_groups.csv')]
    gids = {g[0] for g in groups}
    plan.append(('groups', 'id,courseid,name,timecreated', *write('groups', 'id,courseid,name,timecreated', groups)))
    gm_all = gm_in = 0

    def gm_rows():
        nonlocal gm_all, gm_in
        for r in rows('dlu_groups_members.csv'):
            gm_all += 1
            if r[1] in gids:
                gm_in += 1
                yield [r[0], r[1], r[2], r[3]]
    plan.append(('groups_members', 'id,groupid,userid,timeadded', *write('groups_members', 'id,groupid,userid,timeadded', gm_rows())))
    log(f'dlu_groups_members.csv: {gm_all:,} dòng, nạp {gm_in:,} dòng thuộc nhóm có trong dlu_groups')

    plan.append(('cohort', 'id,name', *write('cohort', 'id,name', ([r[0], r[2]] for r in rows('dlu_cohort.csv')))))
    plan.append(('cohort_members', 'id,cohortid,userid,timeadded',
                 *write('cohort_members', 'id,cohortid,userid,timeadded', ([r[0], r[1], r[2], r[3]] for r in rows('dlu_cohort_members.csv')))))
    # question (Moodle 3.x): id(0), defaultmark(8), qtype(10).
    plan.append(('question', 'id,qtype,defaultmark', *write('question', 'id,qtype,defaultmark', ([r[0], r[10], r[8]] for r in rows('dlu_question.csv')))))
    # grade_categories: mọi cột trừ fullname (5).
    cols = 'id,courseid,parent,depth,path,aggregation,keephigh,droplow,aggregateonlygraded,aggregateoutcomes,timecreated,timemodified,hidden'
    plan.append(('grade_categories', cols, *write('grade_categories', cols, (r[0:5] + r[6:14] for r in rows('dlu_grade_categories.csv')))))
    plan.append(('scale', 'id,courseid,name', *write('scale', 'id,courseid,name', ([r[0], r[1], r[3]] for r in rows('dlu_scale.csv')))))

    # Một giao dịch: xóa (con trước cha) rồi nạp lại.
    order_delete = ['groups_members', 'cohort_members', 'user_status', 'log', 'notifications', 'groups', 'cohort',
                    'question', 'grade_categories', 'scale']
    script = os.path.join(STAGE, 'load.sql')
    with open(script, 'w', encoding='utf-8') as f:
        f.write('\\set ON_ERROR_STOP on\nBEGIN;\n')
        for t in order_delete:
            f.write(f'DELETE FROM moodle_ext.{t};\n')
        for t, c, path, _ in plan:
            f.write(f"\\copy moodle_ext.{t} ({c}) FROM '{path}' WITH (FORMAT text)\n")
        f.write('COMMIT;\nANALYZE moodle_ext.log;\n')
    r = subprocess.run([PSQL, '-d', DB, '-q', '-f', script], capture_output=True, text=True, encoding='utf-8')
    if r.returncode != 0:
        sys.exit('Nạp thất bại (giao dịch đã hủy, moodle_ext giữ nguyên). Xem nhật ký PostgreSQL.')
    for t, _, path, n in plan:
        got = int(psql(f'SELECT count(*) FROM moodle_ext.{t}'))
        log(f'moodle_ext.{t}: tệp trung gian {n:,} dòng, trong CSDL {got:,}' + ('' if got == n else '  ← LỆCH'))
    att = psql("SELECT count(*), count(att_sessionid) FROM moodle_ext.log WHERE eventname LIKE '\\\\mod_attendance\\\\%'")
    log(f'Sự kiện mod_attendance (tổng | có sessionid): {att}')
    cm = psql('SELECT count(*), count(cmid) FROM moodle_ext.notifications')
    log(f'Thông báo (tổng | có cmid): {cm}')
    for _, _, path, _ in plan:
        os.remove(path)
    os.remove(script)
    log('Đã xóa tệp trung gian.')
    stamp = datetime.datetime.now().strftime('%Y%m%d-%H%M%S')
    with open(os.path.join(REPORT_DIR, f'import-v4-report-{stamp}.txt'), 'w', encoding='utf-8') as f:
        f.write('\n'.join(report) + '\n')


if __name__ == '__main__':
    main()
