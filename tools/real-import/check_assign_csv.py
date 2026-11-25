"""24/11 — đọc thẳng dlu_assign.csv (bản xuất Moodle, không dòng tiêu đề) cho vài id bài, in course/tên/hạn/ngày mở.
Cột theo install.xml MOODLE_401_STABLE: 0 id, 1 course, 2 name, ..., 10 duedate, 11 allowsubmissionsfromdate.
Dùng: python -I tools/real-import/check_assign_csv.py <đường dẫn csv> <id> [<id> ...]"""
import csv, sys, datetime
csv.field_size_limit(1 << 30)
path, ids = sys.argv[1], set(sys.argv[2:])
def day(v):
    return '' if v in ('', 'NULL', '0') else datetime.datetime.fromtimestamp(int(v), datetime.timezone(datetime.timedelta(hours=7))).date().isoformat()
with open(path, encoding='utf-8', newline='') as f:
    for row in csv.reader(f):
        if row and row[0] in ids:
            print(f"id={row[0]} course={row[1]} name={row[2][:35]!r} duedate={day(row[10])} opens={day(row[11])} cols={len(row)}")
