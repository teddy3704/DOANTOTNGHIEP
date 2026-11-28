"""27/11 — Kiểm kê CHỈ ĐỌC 13 tệp CSV (xuất LMS 12/11/2026, không dòng tiêu đề).

In/ghi cho từng tệp: số bản ghi (theo trình đọc CSV), phân bố số trường, các bản ghi lệch số trường (chỉ số thứ tự),
và cho từng cột: số ô rỗng/NULL, số ô là số nguyên, độ dài lớn nhất, số giá trị khác nhau (giới hạn đếm).
KHÔNG in giá trị của bất kỳ ô nào (dữ liệu cá nhân).

Dùng: python -I tools/import_27_11/inventory.py [--data <thư mục>] [--out <tệp .md>]
      hoặc đặt DLU_DATA_27_11. Mặc định không ghi tệp, chỉ in.
"""
import argparse
import csv
import os
import sys

csv.field_size_limit(10**9)

EXPECTED = {
    'dlu_user.csv': 15, 'dlu_logstore_standard_log.csv': 21, 'dlu_notifications.csv': 15, 'dlu_groups.csv': 8,
    'dlu_groups_members.csv': 6, 'dlu_groupings.csv': 9, 'dlu_cohort.csv': 11, 'dlu_cohort_members.csv': 4,
    'dlu_question.csv': 20, 'dlu_question_attempts.csv': 14, 'dlu_grade_categories.csv': 14, 'dlu_scale.csv': 8,
    'dlu_sessions.csv': 5,
}
DISTINCT_CAP = 200_000


def is_int(v):
    if not v:
        return False
    if v[0] == '-':
        v = v[1:]
    return v.isdigit()


def scan(path, expected):
    counts = {}
    odd = []
    cols = []
    n = 0
    with open(path, encoding='utf-8-sig', newline='') as f:
        for i, row in enumerate(csv.reader(f)):
            n += 1
            counts[len(row)] = counts.get(len(row), 0) + 1
            if len(row) != expected:
                if len(odd) < 20:
                    odd.append((i + 1, len(row)))
                continue
            while len(cols) < len(row):
                cols.append({'empty': 0, 'int': 0, 'maxlen': 0, 'distinct': set(), 'capped': False})
            for c, v in zip(cols, row):
                if v == '' or v == 'NULL' or v == '\\N':
                    c['empty'] += 1
                    continue
                if is_int(v):
                    c['int'] += 1
                if len(v) > c['maxlen']:
                    c['maxlen'] = len(v)
                if not c['capped']:
                    c['distinct'].add(hash(v))
                    if len(c['distinct']) > DISTINCT_CAP:
                        c['capped'] = True
    return n, counts, odd, cols


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--data', default=os.environ.get('DLU_DATA_27_11'))
    ap.add_argument('--out')
    a = ap.parse_args()
    if not a.data or not os.path.isdir(a.data):
        sys.exit('Thiếu thư mục dữ liệu (--data hoặc DLU_DATA_27_11).')
    lines = ['# Kiểm kê tệp CSV 27/11 (chỉ số đếm, không có giá trị ô)', '']
    for name, exp in EXPECTED.items():
        p = os.path.join(a.data, name)
        if not os.path.exists(p):
            lines.append(f'## {name}: THIẾU TỆP')
            continue
        n, counts, odd, cols = scan(p, exp)
        lines.append(f'## {name}')
        lines.append(f'- Bản ghi: {n:,}; số trường mong đợi {exp}; phân bố số trường: '
                     + ', '.join(f'{k} trường × {v:,}' for k, v in sorted(counts.items())))
        if odd:
            lines.append('- Bản ghi lệch (thứ tự bản ghi, số trường): ' + ', '.join(f'#{i}:{k}' for i, k in odd))
        lines.append('')
        lines.append('| Cột | Rỗng | Số nguyên | Độ dài max | Giá trị khác nhau |')
        lines.append('|---|---|---|---|---|')
        for idx, c in enumerate(cols):
            d = f'>{DISTINCT_CAP:,}' if c['capped'] else f"{len(c['distinct']):,}"
            lines.append(f"| {idx} | {c['empty']:,} | {c['int']:,} | {c['maxlen']:,} | {d} |")
        lines.append('')
    text = '\n'.join(lines)
    if a.out:
        os.makedirs(os.path.dirname(a.out), exist_ok=True)
        with open(a.out, 'w', encoding='utf-8') as f:
            f.write(text + '\n')
    print(text)


if __name__ == '__main__':
    main()
