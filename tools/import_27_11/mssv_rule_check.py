"""27/11 — Kiểm (chỉ đếm) quy tắc ứng viên suy MSSV cho SV ghi danh CNTT chưa có MSSV 7 chữ số ở tên đăng nhập:
"chuỗi 7 chữ số DUY NHẤT trong tên đăng nhập, nếu không có thì trong phần trước @ của email".
Tất định: mỗi tài khoản có đúng một chuỗi 7 chữ số; không trùng: không hai tài khoản cùng một mã. Không áp dụng — chỉ đề xuất.
"""
import csv
import os
import re
import subprocess
from collections import Counter

csv.field_size_limit(10**9)
DATA = os.environ['DLU_DATA_27_11']
PSQL = os.environ['DLU_PSQL']
r = subprocess.run([PSQL, '-d', 'lms_mobile_group_real_v4', '-At', '-c',
                    'SELECT DISTINCT userid FROM realimport.student_enrolments EXCEPT SELECT userid FROM moodle_ext.excluded_users'],
                   capture_output=True, text=True, encoding='utf-8')
enrolled = set(r.stdout.split())
seven = re.compile(r'(?<!\d)\d{7}(?!\d)')
codes, kinds = {}, Counter()
with open(os.path.join(DATA, 'dlu_user.csv'), encoding='utf-8-sig', newline='') as f:
    for row in csv.reader(f):
        if len(row) < 8 or row[0] not in enrolled:
            continue
        user, local = row[5], row[7].split('@', 1)[0]
        if re.fullmatch(r'\d{7}', user):
            codes[row[0]] = user
            kinds['tên đăng nhập 7 chữ số'] += 1
            kinds['  …và email chứa đúng mã đó' if user in seven.findall(local) else '  …email KHÔNG chứa mã đó'] += 1
            continue
        u7, e7 = set(seven.findall(user)), set(seven.findall(local))
        if len(u7) == 1:
            codes[row[0]] = next(iter(u7))
            kinds['suy từ tên đăng nhập (một chuỗi 7 số)'] += 1
            kinds['  …email chứa cùng mã' if codes[row[0]] in e7 else '  …email không chứa mã đó'] += 1
        elif not u7 and len(e7) == 1:
            codes[row[0]] = next(iter(e7))
            kinds['suy từ email (một chuỗi 7 số)'] += 1
        else:
            kinds['không suy được (0 hoặc nhiều chuỗi 7 số)'] += 1
dup = sum(1 for c, k in Counter(codes.values()).items() if k > 1)
for k, v in kinds.items():
    print(f'{k}: {v:,}')
print(f'Tổng có mã: {len(codes):,}; mã bị trùng giữa các tài khoản: {dup:,}')
