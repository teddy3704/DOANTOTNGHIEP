"""28/11 (P4) — Quét TOÀN BỘ lịch sử git (mọi commit, mọi nhánh) tìm chuỗi giống khóa/mật khẩu.

Chỉ in: commit (ngắn), đường dẫn, loại mẫu, số lần. KHÔNG in chuỗi khớp hay dòng chứa nó.
Chạy: python tools/privacy/scan_secrets_history.py [repo]   -> mã thoát 1 nếu có phát hiện.
Giá trị mẫu rõ ràng là giả (test-only, placeholder, ${ENV}) được bỏ qua; xem ALLOW.
"""
import collections
import re
import subprocess
import sys

PATTERNS = {
    "private_key_block": re.compile(r"-----BEGIN (?:RSA |EC |OPENSSH |DSA )?PRIVATE KEY-----"),
    "aws_key": re.compile(r"AKIA[0-9A-Z]{16}"),
    "github_token": re.compile(r"gh[pousr]_[A-Za-z0-9]{30,}"),
    "slack_token": re.compile(r"xox[abpr]-[A-Za-z0-9-]{10,}"),
    "jwt_literal": re.compile(r"eyJ[A-Za-z0-9_-]{10,}\.eyJ[A-Za-z0-9_-]{10,}\.[A-Za-z0-9_-]{10,}"),
    "bcrypt_hash": re.compile(r"\$2[aby]\$\d\d\$[./A-Za-z0-9]{53}"),
    "postgres_url_with_password": re.compile(r"postgres(?:ql)?://[^:/\s]+:[^@\s]{4,}@"),
    "assignment": re.compile(
        r"(?i)\b(password|passwd|pwd|secret|api[_-]?key|access[_-]?token|jwt[_-]?secret|storePassword|keyPassword)"
        r"\b\s*[:=]\s*[\"']?([^\s\"',;{}()]{8,})"),
}
# Giá trị không phải bí mật: biến môi trường, placeholder, chuỗi kiểm thử đặt tên rõ ràng.
ALLOW = re.compile(r"(?i)^(\$\{|\$env|\$\(|<|%|change|your|example|placeholder|dummy|xxx|test|isolated-test|"
                   r"not-for|fake|sample|redacted|\*{3})|test-only|only-for-test|_test_|isolated")


CODE = re.compile(r"^(?:[A-Za-z_$][A-Za-z0-9_$]*)(?:(?:\.|\?\.|!\.)[A-Za-z_$][A-Za-z0-9_$]*|\[[^\]]*\]?|\(\)?)*$")


def git(*args, repo="."):
    return subprocess.run(["git", "-C", repo, *args], check=True, capture_output=True).stdout.decode("utf-8", "replace")


def main(repo):
    commits = git("rev-list", "--all", repo=repo).split()
    hits = collections.Counter()
    for c in commits:
        out = git("show", "--no-color", "--format=", "--unified=0", c, repo=repo)
        path = None
        for line in out.splitlines():
            if line.startswith("+++ "):
                path = line[6:] if line.startswith("+++ b/") else line[4:]
                continue
            if not line.startswith("+") or line.startswith("+++"):
                continue
            for name, rx in PATTERNS.items():
                for m in rx.finditer(line):
                    kind = name
                    if name == "assignment":
                        v = m.group(2)
                        if ALLOW.search(v):
                            continue
                        # Hình dạng giá trị (không in giá trị): biểu thức mã (biến/thuộc tính) hay chuỗi cố định.
                        kind += ":code_expr" if CODE.match(v) else f":literal(len={len(v)})"
                    hits[(c[:8], path, kind)] += 1
    print(f"commit đã quét: {len(commits)}; vị trí khớp: {len(hits)}")
    for (c, p, n), k in sorted(hits.items()):
        print(f"{c}  {p}  {n}  x{k}")
    return 1 if hits else 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1] if len(sys.argv) > 1 else "."))
