"""28/11 — Quét lịch sử git của MỘT ref tìm MSSV (lms.user.idnumber) và tên đăng nhập LMS thật (lms.user.username).

Nạp các mã từ CSDL vào bộ nhớ; chỉ in commit, đường dẫn và số lần khớp — không in mã. Mã của chủ dự án được phép.
Chỉ tính token đứng riêng (ranh giới từ), MSSV 7 chữ số, tên đăng nhập ≥ 5 ký tự có chữ.
Dùng: python -I tools/privacy/scan_ids_history.py <ref> [<db>]   (DLU_PSQL, PGHOST/PGPORT/PGUSER)
"""
import collections
import os
import re
import subprocess
import sys

ALLOWED = {'2212472'}


def load(db):
    out = subprocess.run([os.environ['DLU_PSQL'], '-X', '-At', '-d', db, '-c',
                          'SELECT idnumber FROM lms."user" UNION SELECT username FROM lms."user"'],
                         check=True, capture_output=True, text=True, encoding='utf-8').stdout.split('\n')
    ids = set()
    for x in out:
        x = x.strip().lower()
        if re.fullmatch(r'\d{7}', x) or (len(x) >= 5 and re.search(r'[a-z]', x) and re.fullmatch(r'[a-z0-9._-]+', x)):
            ids.add(x)
    return ids - ALLOWED


def main(ref, db):
    ids = load(db)
    print(f'Đã nạp {len(ids):,} mã (không in).')
    commits = subprocess.run(['git', 'rev-list', ref], check=True, capture_output=True, text=True).stdout.split()
    hits = collections.Counter()
    for c in commits:
        diff = subprocess.run(['git', 'show', '--no-color', '--format=', '--unified=0', c],
                              capture_output=True).stdout.decode('utf-8', 'replace')
        path = None
        for line in diff.splitlines():
            if line.startswith('+++ '):
                path = line[6:] if line.startswith('+++ b/') else line[4:]
            elif line.startswith('+'):
                for tok in re.findall(r'[A-Za-z0-9._-]+', line.lower()):
                    if tok in ids:
                        hits[(c[:8], path)] += 1
    print(f'Commit đã quét: {len(commits)}; commit có khớp: {len({c for c, _ in hits})}; tổng lần khớp: {sum(hits.values())}')
    for (c, p), n in sorted(hits.items()):
        print(f'{c}  {p}  x{n}')
    return 1 if hits else 0


if __name__ == '__main__':
    sys.exit(main(sys.argv[1], sys.argv[2] if len(sys.argv) > 2 else 'lms_mobile_group_real_v4'))
