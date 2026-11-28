"""27/11 — Quét rò rỉ họ tên / email của người dùng thật trong cây thư mục (repo, build, APK đã giải nén, log, docs).

Nạp họ tên (ghép cả hai thứ tự firstname/lastname) và email từ lms_mobile_group_real_v4 VÀO BỘ NHỚ, rồi tìm trong các tệp.
Chỉ in ĐƯỜNG DẪN tệp và SỐ LẦN khớp — không bao giờ in chuỗi khớp. Họ tên chỉ tính khi có ≥ 2 từ và ≥ 8 ký tự (tránh
khớp nhầm một từ thông thường). Danh sách được phép (người trong nhóm/hướng dẫn) bỏ qua.

Biến môi trường: DLU_PSQL, PGHOST/PGPORT/PGUSER. Dùng: python -I tools/privacy/scan_names.py <thư mục> [<thư mục> ...]
Mã thoát 1 nếu có khớp ngoài danh sách được phép.
"""
import os
import re
import subprocess
import sys
import unicodedata

PSQL = os.environ['DLU_PSQL']
ALLOWED = ['Phan Văn Tiến', 'Đỗ Quốc Vương', 'Nguyễn Thị Luật', 'Phan Thị Thanh Nga']
SKIP_DIRS = {'.git', '.dart_tool', 'node_modules', '.gradle'}
TEXT_EXT_SKIP = {'.png', '.jpg', '.jpeg', '.webp', '.gif', '.ico', '.zip', '.jar', '.class', '.so', '.dex', '.keystore',
                 '.jks', '.dump', '.apk', '.aab', '.ttf', '.otf'}
MAX_BYTES = 50 * 1024 * 1024
WITH_LINES = os.environ.get('SCAN_WITH_LINES') == '1'  # chỉ số dòng, vẫn không in chuỗi khớp


def norm(s):
    return ' '.join(unicodedata.normalize('NFC', s).split()).lower()


def load():
    sql = ("SELECT firstname, lastname, email FROM lms.\"user\" UNION "
           "SELECT firstname, lastname, NULL FROM moodle_ext.user_status")
    r = subprocess.run([PSQL, '-d', 'lms_mobile_group_real_v4', '-At', '-F', '\x1f', '-c', sql],
                       capture_output=True, text=True, encoding='utf-8')
    if r.returncode != 0:
        sys.exit('Không đọc được danh sách từ CSDL.')
    allowed = {norm(a) for a in ALLOWED}
    needles = set()
    for line in r.stdout.splitlines():
        f, l, e = (line.split('\x1f') + ['', '', ''])[:3]
        for full in (f'{f} {l}', f'{l} {f}'):
            n = norm(full)
            if len(n.split()) >= 2 and len(n) >= 8 and n not in allowed:
                needles.add(n)
        if e and '@' in e:
            needles.add(norm(e))
    return needles


def main():
    roots = sys.argv[1:]
    if not roots:
        sys.exit('Thiếu thư mục cần quét.')
    needles = load()
    pattern = re.compile('|'.join(re.escape(n) for n in sorted(needles, key=len, reverse=True)))
    print(f'Đã nạp {len(needles):,} chuỗi cần tìm (không in).')
    hits_total, files = 0, 0
    for root in roots:
        for dirpath, dirnames, filenames in os.walk(root):
            dirnames[:] = [d for d in dirnames if d not in SKIP_DIRS]
            for fn in filenames:
                p = os.path.join(dirpath, fn)
                if os.path.splitext(fn)[1].lower() in TEXT_EXT_SKIP:
                    continue
                try:
                    if os.path.getsize(p) > MAX_BYTES:
                        continue
                    with open(p, 'rb') as fh:
                        raw = fh.read()
                except OSError:
                    continue
                files += 1
                decoded = raw.decode('utf-8', errors='ignore')
                n, lines = 0, []
                # Cả tệp (bắt tên bị xuống dòng giữa chừng) để đếm; từng dòng để biết vị trí (tùy chọn).
                n = sum(1 for _ in pattern.finditer(norm(decoded)))
                if n and WITH_LINES:
                    lines = [k for k, line in enumerate(decoded.splitlines(), 1) if pattern.search(norm(line))]
                if n:
                    hits_total += n
                    print(f'KHỚP {n} lần: {p}' + (f' (dòng {", ".join(map(str, lines[:10]))})' if lines else ''))
    print(f'Đã quét {files:,} tệp; tổng số lần khớp ngoài danh sách được phép: {hits_total}')
    sys.exit(1 if hits_total else 0)


if __name__ == '__main__':
    main()
