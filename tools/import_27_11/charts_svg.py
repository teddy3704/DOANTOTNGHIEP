"""27/11 — Vẽ hình cho báo cáo đồ án (SVG tĩnh, không cần thư viện ngoài) từ các CSV tổng hợp.

Chỉ đọc các CSV số đếm do database/audit/2026-11-27_report_figures.sql xuất ra; không đọc dữ liệu cá nhân.
Cách chạy:  python tools/import_27_11/charts_svg.py D:\\DLU-LMS\\RealData\\bao-cao-27-11
Kết quả: <thư mục>/hinh/*.svg (+ index.html để xem nhanh). Hình nằm ngoài repo vì là số liệu của Trường.
"""
import csv
import sys
from pathlib import Path

BLUE, RED, YELLOW, GREEN = "#257de0", "#ec4647", "#f2a600", "#008a17"
INK, INK2, GRID = "#191919", "#666666", "#e6e6e6"
FONT = "font-family=\"Segoe UI, Arial, sans-serif\""
W, H = 720, 360
L, R, T, B = 70, 24, 56, 64  # lề


def fmt(n):
    if isinstance(n, float):
        return f"{n:.1f}".replace(".", ",")
    return f"{n:,}".replace(",", ".")


def nice_max(v):
    mag = 10 ** (len(str(int(v))) - 1)
    for k in (1, 2, 2.5, 5, 10):
        if k * mag >= v:
            return k * mag
    return 10 * mag


def frame(title, subtitle):
    return [
        f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}" {FONT}>',
        f'<rect width="{W}" height="{H}" fill="#ffffff"/>',
        f'<text x="{L}" y="24" font-size="16" font-weight="600" fill="{INK}">{title}</text>',
        f'<text x="{L}" y="44" font-size="12" fill="{INK2}">{subtitle}</text>',
    ]


def bar_path(x, y, w, h, r=4):
    """Cột có hai góc trên bo tròn, đáy vuông nằm trên trục."""
    r = min(r, w / 2, h)
    return (f'M{x:.1f},{y + h:.1f} L{x:.1f},{y + r:.1f} Q{x:.1f},{y:.1f} {x + r:.1f},{y:.1f} '
            f'L{x + w - r:.1f},{y:.1f} Q{x + w:.1f},{y:.1f} {x + w:.1f},{y + r:.1f} L{x + w:.1f},{y + h:.1f} Z')


def y_axis(out, vmax, suffix="", ticks=None):
    ticks = ticks or (5 if str(vmax)[0] in "15" else 4)
    ph = H - T - B
    for i in range(ticks + 1):
        v = vmax * i / ticks
        y = T + ph - ph * i / ticks
        out.append(f'<line x1="{L}" x2="{W - R}" y1="{y:.1f}" y2="{y:.1f}" stroke="{GRID if i else "#bdbdbd"}" stroke-width="1"/>')
        lab = fmt(int(v)) if float(v).is_integer() else fmt(float(v))
        out.append(f'<text x="{L - 8}" y="{y + 4:.1f}" font-size="11" fill="{INK2}" text-anchor="end">{lab}{suffix}</text>')


def bars(title, subtitle, labels, values, color=BLUE, suffix="", label_every=True, highlight=None, fname=None):
    vmax = nice_max(max(values))
    out = frame(title, subtitle)
    y_axis(out, vmax, suffix)
    pw, ph = W - L - R, H - T - B
    n = len(values)
    slot = pw / n
    bw = min(56, slot * 0.62)
    for i, (lab, v) in enumerate(zip(labels, values)):
        x = L + slot * i + (slot - bw) / 2
        h = ph * v / vmax
        y = T + ph - h
        out.append(f'<path d="{bar_path(x, y, bw, h)}" fill="{color}"><title>{lab}: {fmt(v)}{suffix}</title></path>')
        if label_every or (highlight and i in highlight):
            out.append(f'<text x="{x + bw / 2:.1f}" y="{y - 6:.1f}" font-size="11" fill="{INK}" text-anchor="middle">{fmt(v)}{suffix}</text>')
        out.append(f'<text x="{x + bw / 2:.1f}" y="{T + ph + 18:.1f}" font-size="11" fill="{INK2}" text-anchor="middle">{lab}</text>')
    out.append("</svg>")
    return "\n".join(out)


def grouped(title, subtitle, cats, series, suffix=""):
    """series: [(tên, màu, [giá trị theo cats])] — có chú giải và nhãn trực tiếp."""
    vmax = nice_max(max(max(s[2]) for s in series))
    out = frame(title, subtitle)
    y_axis(out, vmax, suffix)
    pw, ph = W - L - R, H - T - B
    slot = pw / len(cats)
    bw = min(44, slot * (0.32 if len(series) < 3 else 0.24))
    gap = 2
    total = bw * len(series) + gap * (len(series) - 1)
    for ci, cat in enumerate(cats):
        x0 = L + slot * ci + (slot - total) / 2
        for si, (name, color, vals) in enumerate(series):
            v = vals[ci]
            x = x0 + si * (bw + gap)
            h = ph * v / vmax
            y = T + ph - h
            out.append(f'<path d="{bar_path(x, y, bw, h)}" fill="{color}"><title>{name} · {cat}: {fmt(v)}{suffix}</title></path>')
            out.append(f'<text x="{x + bw / 2:.1f}" y="{y - 6:.1f}" font-size="11" fill="{INK}" text-anchor="middle">{fmt(v)}{suffix}</text>')
        out.append(f'<text x="{L + slot * ci + slot / 2:.1f}" y="{T + ph + 18:.1f}" font-size="11" fill="{INK2}" text-anchor="middle">{cat}</text>')
    lx = L
    for name, color, _ in series:  # chú giải
        out.append(f'<rect x="{lx}" y="{H - 22}" width="12" height="12" rx="2" fill="{color}"/>')
        out.append(f'<text x="{lx + 18}" y="{H - 12}" font-size="12" fill="{INK}">{name}</text>')
        lx += 18 + 9 * len(name) + 24
    out.append("</svg>")
    return "\n".join(out)


def read(p):
    with open(p, encoding="utf-8-sig", newline="") as f:
        return list(csv.DictReader(f))


def ddmm(iso):
    y, m, d = iso.split("-")
    return f"{d}/{m}"


def main(base, suffix=""):
    """suffix: "-28-11" đọc các CSV chạy lại sau đồng hồ dữ liệu (P1) và ghi vào hinh-28-11/."""
    base = Path(base)
    out = base / f"hinh{suffix}"
    out.mkdir(exist_ok=True)
    figs = {}

    order = ["0–6 ngày", "7–13 ngày", "≥ 14 ngày", "chưa vào"]
    pb = {r["nhom_ngay"]: int(r["ghi_danh"]) for r in read(base / f"phan-bo-ngay-khong-truy-cap{suffix}.csv")}
    tot = sum(pb.values())
    figs["h1-phan-bo-ngay-khong-truy-cap"] = bars(
        "Số ngày kể từ lần vào học phần gần nhất",
        f"Ghi danh sinh viên học kỳ hiện tại (n = {fmt(tot)}), tính đến 12/11/2026 20:51 (mốc dữ liệu)",
        order, [pb[k] for k in order])

    bc = read(base / f"bang-cheo-muc-x-truy-cap{suffix}.csv")
    by = {}
    for r in bc:
        by.setdefault(r["muc_canh_bao"], {})[r["nhom_ngay"]] = int(r["ghi_danh"])
    ser = []
    for muc, color in (("Đỏ", RED), ("Vàng", YELLOW), ("Xanh", GREEN)):
        if muc not in by:
            continue
        s = sum(by[muc].values())
        ser.append((f"Mức {muc} (n = {fmt(s)})", color, [round(100 * by[muc][k] / s, 1) for k in order]))
    figs["h2-muc-canh-bao-x-truy-cap"] = grouped(
        "Tỷ lệ ghi danh theo số ngày không vào LMS, tách theo mức cảnh báo",
        "Trong mỗi mức, % ghi danh thuộc từng nhóm ngày (mô tả tại một thời điểm, không phải dự báo)",
        order, ser, suffix="%")

    hd = read(base / f"hoat-dong-theo-tuan{suffix}.csv")
    weeks = [ddmm(r["tuan_bat_dau"]) for r in hd]
    figs["h3-su-kien-theo-tuan"] = bars(
        "Sự kiện của sinh viên trên LMS theo tuần",
        "Tuần bắt đầu thứ Hai (giờ Việt Nam); tuần đầu và tuần cuối không đủ 7 ngày",
        weeks, [int(r["su_kien"]) for r in hd], label_every=False, highlight={0, len(hd) - 1, 2})
    figs["h4-sinh-vien-hoat-dong-theo-tuan"] = bars(
        "Số sinh viên có hoạt động trên LMS theo tuần",
        "Sinh viên ghi danh học phần CNTT có ít nhất một sự kiện trong tuần",
        weeks, [int(r["sinh_vien_hoat_dong"]) for r in hd])

    tb = read(base / f"thong-bao-theo-tuan{suffix}.csv")
    tw = [ddmm(r["tuan_bat_dau"]) for r in tb]
    figs["h5-thong-bao-theo-tuan"] = bars(
        "Thông báo LMS gửi đi theo tuần",
        "13/10–12/11/2026; tuần cuối không đủ 7 ngày",
        tw, [int(r["thong_bao"]) for r in tb])
    figs["h6-ty-le-da-doc-theo-tuan"] = bars(
        "Tỷ lệ thông báo được đánh dấu đã đọc trong LMS",
        "Cận dưới: đọc qua email hoặc chỉ xem danh sách có thể không được ghi nhận",
        tw, [round(100 * int(r["co_timeread"]) / int(r["thong_bao"]), 1) for r in tb], suffix="%")

    html = ["<!doctype html><meta charset='utf-8'><title>Hình báo cáo 27/11</title><body style='background:#f4f4f4'>"]
    for name, svg in figs.items():
        (out / f"{name}.svg").write_text(svg, encoding="utf-8")
        html.append(f"<p style='font:13px Segoe UI'>{name}.svg</p><img src='{name}.svg'>")
    (out / "index.html").write_text("\n".join(html), encoding="utf-8")
    print(f"{len(figs)} hình -> {out}")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else r"D:\DLU-LMS\RealData\bao-cao-27-11",
         sys.argv[2] if len(sys.argv) > 2 else "")
