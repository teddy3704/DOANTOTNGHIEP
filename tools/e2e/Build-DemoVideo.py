"""01/12 — Dựng video demo 1920x1080 từ các đoạn quay điện thoại (tools/e2e/Record-FullDemo.ps1).

Bố cục: màn hình điện thoại bên trái, bên phải là tên phần + chú thích từng thao tác (đổi đúng lúc thao tác bắt đầu),
chân trang ghi nguồn dữ liệu. Có cảnh mở đầu và kết thúc. Bước quay bị lỗi không có chú thích riêng.
Dùng: python Build-DemoVideo.py <thư mục đoạn quay> <tệp mp4 đầu ra>
"""
import json
import os
import subprocess
import sys
import textwrap

import imageio_ffmpeg

FF = imageio_ffmpeg.get_ffmpeg_exe()
src_dir, out_file = sys.argv[1], sys.argv[2]
work = os.path.join(src_dir, '_build')
os.makedirs(work, exist_ok=True)
FONT = 'C\\:/Windows/Fonts/arial.ttf'
FONT_B = 'C\\:/Windows/Fonts/arialbd.ttf'
BG = '0xF3F6EE'
GREEN = '0x2F5D0A'
INK = '0x1F2A16'
MUTED = '0x5B6650'
FOOT = 'Dữ liệu LMS thật của Trường Đại học Đà Lạt · bản xuất 12/11/2026 · quay trên điện thoại Android thật'


def tf(name, text):
    p = os.path.join(work, name)
    with open(p, 'w', encoding='utf-8', newline=chr(10)) as f:
        f.write(text)
    return p.replace('\\', '/').replace(':', '\\:')


def wrap(text, width):
    return '\n'.join(textwrap.wrap(text, width=width, break_long_words=False))


def run(args):
    r = subprocess.run([FF, '-hide_banner', '-loglevel', 'error', '-y'] + args, capture_output=True, text=True)
    if r.returncode != 0:
        raise SystemExit(r.stderr[-2000:])


def duration(path):
    r = subprocess.run([FF, '-hide_banner', '-i', path], capture_output=True, text=True)
    for line in r.stderr.splitlines():
        if 'Duration:' in line:
            h, m, s = line.split('Duration:')[1].split(',')[0].strip().split(':')
            return int(h) * 3600 + int(m) * 60 + float(s)
    return 0.0


def card(name, title, sub, seconds=4):
    out = os.path.join(work, f'{name}.mp4')
    vf = (f"drawtext=expansion=none:fontfile='{FONT_B}':textfile='{tf(name + '-t.txt', wrap(title, 34))}':fontcolor={GREEN}:fontsize=64:"
          f"x=(w-text_w)/2:y=(h/2)-140:line_spacing=18,"
          f"drawtext=expansion=none:fontfile='{FONT}':textfile='{tf(name + '-s.txt', wrap(sub, 60))}':fontcolor={INK}:fontsize=36:"
          f"x=(w-text_w)/2:y=(h/2)+40:line_spacing=14")
    run(['-f', 'lavfi', '-i', f'color=c={BG}:s=1920x1080:d={seconds}:r=30', '-vf', vf,
         '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '24', '-preset', 'veryfast', out])
    return out


def segment(seg, idx):
    src = os.path.join(src_dir, seg['file'])
    if not os.path.exists(src) or os.path.getsize(src) < 10000:
        print('bỏ qua (không có video):', seg['name'])
        return None
    dur = duration(src)
    steps = [s for s in seg['steps'] if s.get('ok')]
    filters = [
        f"[0:v]scale=-2:1000,setsar=1[ph]",
        f"color=c={BG}:s=1920x1080:r=30:d={dur:.2f}[bg]",
        f"[bg][ph]overlay=x=150:y=40:shortest=1[base]",
    ]
    chain = '[base]'
    draws = [
        f"drawtext=expansion=none:fontfile='{FONT}':text='{idx:02d}':fontcolor={MUTED}:fontsize=40:x=760:y=110",
        f"drawtext=expansion=none:fontfile='{FONT_B}':textfile='{tf(seg['name'] + '-title.txt', wrap(seg['title'], 36))}':"
        f"fontcolor={GREEN}:fontsize=50:x=760:y=170:line_spacing=12",
        f"drawbox=x=760:y=320:w=1060:h=4:color={GREEN}@0.6:t=fill",
        f"drawtext=expansion=none:fontfile='{FONT}':textfile='{tf('foot.txt', FOOT)}':fontcolor={MUTED}:fontsize=24:x=760:y=1010",
    ]
    for i, s in enumerate(steps):
        start = max(0.0, float(s['t']))
        end = float(steps[i + 1]['t']) if i + 1 < len(steps) else dur + 1
        if end <= start:
            continue
        draws.append(
            f"drawtext=expansion=none:fontfile='{FONT}':textfile='{tf(f'{seg['name']}-{i}.txt', wrap(s['caption'], 34))}':"
            f"fontcolor={INK}:fontsize=44:x=760:y=380:line_spacing=14:enable='between(t,{start:.2f},{end:.2f})'")
    filters.append(chain + ','.join(draws) + '[v]')
    out = os.path.join(work, f"{idx:02d}-{seg['name']}.mp4")
    run(['-i', src, '-filter_complex', ';'.join(filters), '-map', '[v]', '-r', '30',
         '-c:v', 'libx264', '-pix_fmt', 'yuv420p', '-crf', '26', '-preset', 'veryfast', out])
    print(f"{idx:02d} {seg['name']}: {dur:.1f}s, {len(steps)} chú thích")
    return out


segs = json.load(open(os.path.join(src_dir, 'segments.json'), encoding='utf-8-sig'))
if isinstance(segs, dict):
    segs = [segs]
parts = [card('00-intro', 'Ứng dụng hỗ trợ học tập trên nền tảng LMS',
              'Video demo đầy đủ chức năng · phía sinh viên và phía giảng viên · Nhóm 21, Khoa Công nghệ Thông tin, Trường Đại học Đà Lạt', 5)]
student_done = False
for i, s in enumerate(segs, 1):
    if s['name'].startswith('gv') and not student_done:
        parts.append(card('00-gv', 'Phía giảng viên', 'Lớp tôi dạy, hồ sơ sinh viên, cần hỗ trợ, dự báo qua môn, phân tích, so sánh lớp, điểm danh', 3))
        student_done = True
    if i == 1 and s['name'].startswith('sv'):
        parts.append(card('00-sv', 'Phía sinh viên', 'Tổng quan, lý do cảnh báo, học phần, việc cần làm, điểm cần đạt, học vụ, công cụ học tập', 3))
    p = segment(s, i)
    if p:
        parts.append(p)
parts.append(card('99-end', 'Cảm ơn quý thầy cô đã theo dõi', 'Ứng dụng chạy trên dữ liệu LMS thật · màn hình giảng viên ở chế độ trình chiếu (ẩn mã số sinh viên)', 4))
lst = os.path.join(work, 'list.txt')
with open(lst, 'w', encoding='utf-8') as f:
    for p in parts:
        f.write(f"file '{p.replace(os.sep, '/')}'\n")
run(['-f', 'concat', '-safe', '0', '-i', lst, '-c', 'copy', '-movflags', '+faststart', out_file])
print('OK', out_file, f'{os.path.getsize(out_file) / 1e6:.1f} MB', f'{duration(out_file):.0f}s')
