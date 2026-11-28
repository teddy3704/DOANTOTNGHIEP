"""28/11 (P2) — Liệt kê điểm cuối REST từ mã nguồn (đối chiếu Phụ lục B của báo cáo).

Đọc mọi lớp @RestController trong backend/src/main/java: tiền tố @RequestMapping của lớp + từng
@Get/Post/Put/Delete/PatchMapping. In bảng Markdown (controller, phương thức, đường dẫn) và tổng.
Chạy: python tools/List-Endpoints.py > <tệp>.md
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / "backend" / "src" / "main" / "java"
CLASS_RX = re.compile(r"^@RestController\b(?!Advice)", re.M)
REQ_RX = re.compile(r'@RequestMapping\(\s*(?:value\s*=\s*|path\s*=\s*)?"([^"]*)"')
METHOD_RX = re.compile(r'@(Get|Post|Put|Delete|Patch)Mapping(?:\(\s*(?:value\s*=\s*|path\s*=\s*)?(?:\{\s*)?"([^"]*)"[^)]*\)|\(\s*\)|(?=\s))')


def main():
    rows = []
    for f in sorted(ROOT.rglob("*.java")):
        src = f.read_text(encoding="utf-8")
        if not CLASS_RX.search(src):
            continue
        head = src[: src.find(" class ")]
        m = REQ_RX.search(head)
        prefix = m.group(1) if m else ""
        body = src[src.find(" class "):]
        for mm in METHOD_RX.finditer(body):
            rows.append((f.stem, mm.group(1).upper(), (prefix + (mm.group(2) or "")) or "/"))
    controllers = sorted({r[0] for r in rows})
    print(f"Controller có điểm cuối: {len(controllers)}; điểm cuối: {len(rows)}\n")
    print("| # | Controller | Phương thức | Đường dẫn |\n|---|---|---|---|")
    for i, (c, meth, p) in enumerate(rows, 1):
        print(f"| {i} | {c} | {meth} | `{p}` |")


if __name__ == "__main__":
    sys.stdout.reconfigure(encoding="utf-8")
    main()
