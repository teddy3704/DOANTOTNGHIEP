"""01/12 — đóng gói lại bộ nộp (D:\\DLU-LMS\\Artifacts\\final) theo đúng khuôn ngày 30/11; báo cáo Word/PDF đã nộp khoa nên GIỮ NGUYÊN.

  * sao lưu bản cũ vào _truoc-01-12\\;
  * SOURCE = git archive HEAD, bỏ các tệp tài liệu nội bộ đã bỏ ở bản 30/11 (danh sách tính từ bản cũ), giữ README nộp bài;
  * THESIS\\BaoCaoTongKet (slide mới), VIDEO_DEMO (video mới), SETUP\\TAI_VE_TU_GOOGLE_DRIVE.txt (mã băm mới);
  * TaiLenGoogleDrive: DLU_LMS_debug.apk, lms_mobile_backend.jar, video;  NopLenLMS: slide, video, zip (≤ 20 MB).
Dùng: python Build-Submission.py <slide.pptx> <video.mp4> <apk> <jar>
"""
import hashlib
import io
import os
import shutil
import subprocess
import sys
import zipfile

pptx, video, apk, jar = sys.argv[1:5]
FINAL = r'D:\DLU-LMS\Artifacts\final'
NOP = os.path.join(FINAL, 'Nop_DATN_Nhom21')
LMS = os.path.join(FINAL, 'Nop_DATN_Nhom21_NopLenLMS')
DRIVE = os.path.join(FINAL, 'Nop_DATN_Nhom21_TaiLenGoogleDrive')
BACKUP = os.path.join(FINAL, '_truoc-01-12')
REPO = r'D:\DLU-LMS-Group'


def sha(p):
    h = hashlib.sha256()
    with open(p, 'rb') as f:
        for b in iter(lambda: f.read(1 << 20), b''):
            h.update(b)
    return h.hexdigest()


# 1. Sao lưu (một lần).
if not os.path.exists(BACKUP):
    os.makedirs(BACKUP)
    for d in (NOP, LMS, DRIVE):
        shutil.copytree(d, os.path.join(BACKUP, os.path.basename(d)),
                        ignore=shutil.ignore_patterns('~$*'))
    print('đã sao lưu bản 30/11 vào', BACKUP)

# 2. SOURCE từ git HEAD, bỏ đúng nhóm tệp bản 30/11 đã bỏ.
src_old = os.path.join(BACKUP, 'Nop_DATN_Nhom21', 'DLU_LMS', 'SOURCE')
kept_old = set()
for root, _, files in os.walk(src_old):
    for f in files:
        kept_old.add(os.path.relpath(os.path.join(root, f), src_old).replace('\\', '/'))
base = subprocess.run(['git', '-C', REPO, 'log', '-1', '--format=%H', '--until=2026-11-30 09:49'],
                      capture_output=True, text=True).stdout.strip()
tracked_then = set(subprocess.run(['git', '-C', REPO, 'ls-tree', '-r', '--name-only', base],
                                  capture_output=True, text=True).stdout.split('\n')) - {''}
excluded = tracked_then - kept_old          # tệp có trong git lúc đó nhưng bản nộp đã bỏ
arch = subprocess.run(['git', '-C', REPO, 'archive', '--format=zip', 'HEAD'], capture_output=True).stdout
src_new = os.path.join(NOP, 'DLU_LMS', 'SOURCE')
readme = open(os.path.join(src_old, 'README.md'), 'rb').read()
shutil.rmtree(src_new)
n = 0
with zipfile.ZipFile(io.BytesIO(arch)) as z:
    for i in z.infolist():
        if i.is_dir() or i.filename in excluded:
            continue
        if i.filename.startswith(('docs/', 'backend/docs/')) and i.filename not in kept_old:
            continue                         # tài liệu nội bộ mới sau 30/11 cũng không nộp
        if os.path.basename(i.filename) in ('AGENTS.md', 'CLAUDE.md'):
            continue
        out = os.path.join(src_new, i.filename)
        os.makedirs(os.path.dirname(out), exist_ok=True)
        with open(out, 'wb') as f:
            f.write(z.read(i))
        n += 1
with open(os.path.join(src_new, 'README.md'), 'wb') as f:
    f.write(readme)
print(f'SOURCE: {n} tệp từ HEAD (bỏ {len(excluded)} tệp tài liệu nội bộ như bản 30/11)')

# 3. Slide, video, tệp cài đặt.
shutil.copyfile(pptx, os.path.join(NOP, 'THESIS', 'BaoCaoTongKet_DATN_DLU_LMS.pptx'))
shutil.copyfile(video, os.path.join(NOP, 'VIDEO_DEMO', 'Video_Demo_DLU_LMS.mp4'))
shutil.copyfile(apk, os.path.join(DRIVE, 'DLU_LMS_debug.apk'))
shutil.copyfile(jar, os.path.join(DRIVE, 'lms_mobile_backend.jar'))
shutil.copyfile(video, os.path.join(DRIVE, 'Video_Demo_DLU_LMS.mp4'))
txt = os.path.join(NOP, 'DLU_LMS', 'SETUP', 'TAI_VE_TU_GOOGLE_DRIVE.txt')
t = open(txt, encoding='utf-8-sig').read()
old_lines = [l for l in t.split('\n') if 'lms_mobile_backend.jar' in l or 'DLU_LMS_debug.apk' in l]
for l in old_lines:
    name = 'lms_mobile_backend.jar' if 'lms_mobile_backend.jar' in l else 'DLU_LMS_debug.apk'
    p = jar if name.endswith('.jar') else apk
    if 'byte' in l:
        size = f'{os.path.getsize(p):,}'.replace(',', '.')
        desc = l.split('byte', 1)[1]
        t = t.replace(l, f'  {name:<26} {size} byte{desc}')
    elif len(l.split()) == 2:
        t = t.replace(l, f'  {name:<22}  {sha(p)}')
open(txt, 'w', encoding='utf-8-sig').write(t)

# 4. Thư mục nộp LMS: slide, video, zip.
shutil.copyfile(pptx, os.path.join(LMS, 'BaoCaoTongKet_DATN_DLU_LMS.pptx'))
shutil.copyfile(video, os.path.join(LMS, 'Video_Demo_DLU_LMS.mp4'))
zpath = os.path.join(LMS, 'Nop_DATN_Nhom21.zip')
tmp = zpath + '.tmp'
with zipfile.ZipFile(tmp, 'w', zipfile.ZIP_DEFLATED, compresslevel=9) as z:
    for root, dirs, files in os.walk(NOP):
        for d in dirs:
            p = os.path.join(root, d)
            z.write(p, os.path.relpath(p, FINAL))
        for f in files:
            p = os.path.join(root, f)
            z.write(p, os.path.relpath(p, FINAL))
os.replace(tmp, zpath)
mb = os.path.getsize(zpath) / 1e6
print(f'zip: {mb:.1f} MB {"(VƯỢT 20 MB)" if mb > 20 else "(dưới 20 MB)"}')
for d in (LMS, DRIVE):
    for f in sorted(os.listdir(d)):
        if not f.startswith('~$'):
            print(f'  {os.path.basename(d)}/{f}: {os.path.getsize(os.path.join(d, f)) / 1e6:.1f} MB')
