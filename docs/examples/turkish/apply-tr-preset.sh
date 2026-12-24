#!/bin/sh
# ai-memory için Türkçe optimizasyon ön ayarını uygular (macOS / Linux).
# Mevcut config.toml dosyasını yedekler, LLM ve [auth] anahtarlarını korur,
# [auth] bölümünü daima en sonda tutar ve atomik olarak yazar.

set -eu

default_data_dir() {
    case "$(uname -s)" in
        Darwin) printf '%s\n' "${HOME}/Library/Application Support/ai-memory" ;;
        *) printf '%s\n' "${XDG_DATA_HOME:-$HOME/.local/share}/ai-memory" ;;
    esac
}

DATA_DIR="$(default_data_dir)"
EMBEDDING="bge-m3"
STOCK_UPSTREAM=0
PULL_OLLAMA=0
DRY_RUN=0

usage() {
    cat <<'EOF'
Kullanım: apply-tr-preset.sh [seçenekler]

Seçenekler:
  --data-dir <dizin>          ai-memory veri dizini (varsayılan: platform data_local_dir)
  --embedding <bge-m3|local-e5>
                              Gömme modeli: bge-m3 (Ollama 1024d) veya local-e5 (384d)
  --stock-upstream            Orijinal akitaonrails/ai-memory (v3.8.1) ile uyumlu mod
                              (language="en", turkish_fold kapalı)
  --pull-ollama               bge-m3 seçiliyse `ollama pull bge-m3` çalıştırır
  --dry-run                   Dosyaya yazmadan çıktıyı ekrana basar
  -h, --help                  Bu yardımı gösterir
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --data-dir)
            [ "$#" -ge 2 ] || { printf 'hata: --data-dir bir yol gerektirir\n' >&2; exit 2; }
            DATA_DIR="$2"
            shift 2
            ;;
        --data-dir=*)
            DATA_DIR="${1#--data-dir=}"
            shift
            ;;
        --embedding)
            [ "$#" -ge 2 ] || { printf 'hata: --embedding bir değer gerektirir\n' >&2; exit 2; }
            EMBEDDING="$2"
            shift 2
            ;;
        --embedding=*)
            EMBEDDING="${1#--embedding=}"
            shift
            ;;
        --stock-upstream)
            STOCK_UPSTREAM=1
            shift
            ;;
        --pull-ollama)
            PULL_OLLAMA=1
            shift
            ;;
        --dry-run)
            DRY_RUN=1
            shift
            ;;
        -h|--help)
            usage
            exit 0
            ;;
        *)
            printf 'hata: bilinmeyen seçenek: %s\n' "$1" >&2
            usage >&2
            exit 2
            ;;
    esac
done

case "$EMBEDDING" in
    bge-m3|local-e5) ;;
    *)
        printf 'hata: --embedding yalnızca bge-m3 veya local-e5 olabilir (gelen: %s)\n' "$EMBEDDING" >&2
        exit 2
        ;;
esac

if ! command -v python3 >/dev/null 2>&1; then
    printf 'hata: güvenli TOML güncellemesi için python3 gereklidir\n' >&2
    exit 1
fi

CONFIG_PATH="${DATA_DIR%/}/config.toml"

python3 - "$CONFIG_PATH" "$EMBEDDING" "$STOCK_UPSTREAM" "$DRY_RUN" <<'PY'
import datetime
import os
import pathlib
import re
import shutil
import sys

config_path = pathlib.Path(sys.argv[1])
embedding = sys.argv[2]
stock_upstream = sys.argv[3] == "1"
dry_run = sys.argv[4] == "1"

TR_STOPWORDS_LINE = (
    'stopwords = ["ve", "veya", "ile", "için", "icin", "bir", "bu", "şu", "su", "o", '
    '"da", "de", "ki", "mi", "mı", "mu", "mü", "ne", "ya", "ama", "fakat", "ancak", '
    '"gibi", "daha", "çok", "cok", "en", "her", "hem", "ise", "olarak", "olan", '
    '"kadar", "sonra", "önce", "once", "göre", "gore", "karşı", "karsi", "var", "yok", '
    '"ben", "sen", "biz", "siz", "onlar", "bana", "sana", "bunu", "şunu", "sunu", '
    '"böyle", "boyle", "şöyle", "soyle", "nasıl", "nasil", "neden", "niçin", "nicin", '
    '"hangi", "kim", "nerede", "tüm", "tum", "bütün", "butun", "diğer", "diger", '
    '"bazı", "bazi", "şey", "sey", "artık", "artik", "bile", "sadece", "yalnız", '
    '"yalniz", "üzere", "uzere", "dolayı", "dolayi", "rağmen", "ragmen", "a", "an", '
    '"and", "are", "as", "at", "be", "been", "but", "by", "can", "could", "did", '
    '"do", "does", "for", "from", "had", "has", "have", "how", "i", "if", "in", "is", '
    '"it", "its", "me", "my", "of", "on", "or", "our", "should", "so", "that", "the", '
    '"their", "them", "they", "this", "to", "was", "we", "were", "what", "when", '
    '"where", "which", "who", "why", "will", "with", "would", "you", "your"]'
)

target_language = "en" if stock_upstream else "tr"

if embedding == "bge-m3":
    top_updates = [
        ("language", f'"{target_language}"'),
        ("embedding_provider", '"openai-compat"'),
        ("embedding_base_url", '"http://127.0.0.1:11434/v1"'),
        ("embedding_model", '"bge-m3"'),
        ("embedding_dim", "1024"),
    ]
    top_remove = []
else:
    top_updates = [
        ("language", f'"{target_language}"'),
        ("embedding_provider", '"local"'),
        ("embedding_model", '"multilingual-e5-small"'),
        ("embedding_dim", "384"),
    ]
    top_remove = ["embedding_base_url"]

fts_updates = [] if stock_upstream else [("turkish_fold", "true")]
fts_remove = ["turkish_fold"] if stock_upstream else []
fts_updates.append(("stopwords", TR_STOPWORDS_LINE))

section_updates = [
    ("consolidation", [("input_token_safety_margin", "0.65"), ("output_language", '"Turkish"')]),
    ("retrieval", [("abstract_vectors", "true"), ("query_intent", "true"), ("observation_stream", "true")]),
    ("search.fts", fts_updates),
]
section_remove = {"search.fts": fts_remove}


def set_section_key(lines, key, assignment):
    pat = re.compile(rf"^\s*(?:#\s*)?{re.escape(key)}\s*=")
    for i, line in enumerate(lines):
        if pat.match(line):
            if re.search(r"=\s*\[", line) and "]" not in line:
                j = i + 1
                while j < len(lines) and "]" not in lines[j]:
                    j += 1
                if j < len(lines):
                    lines[i : j + 1] = [assignment]
                    return
            lines[i] = assignment
            return
    lines.append(assignment)


def remove_section_key(lines, key):
    pat = re.compile(rf"^\s*{re.escape(key)}\s*=")
    lines[:] = [line for line in lines if not pat.match(line)]


def build_fresh():
    out = [
        "# ai-memory Türkçe Optimizasyon Yapılandırması",
        f'language = "{target_language}"',
        'bind = "127.0.0.1:49374"',
        'allowed_hosts = ["localhost", "127.0.0.1", "::1"]',
        'log_level = "info"',
        "",
    ]
    for k, v in top_updates:
        if k != "language":
            out.append(f"{k} = {v}")
    for sec, pairs in section_updates:
        out.extend(["", f"[{sec}]"])
        for k, v in pairs:
            out.append(v if k == "stopwords" else f"{k} = {v}")
    out.extend(["", "[auth]", "secure_cookie = false"])
    return "\n".join(out) + "\n"


def update_existing(raw):
    lines = raw.splitlines()
    while lines and lines[-1] == "":
        lines.pop()

    blocks = []
    cur_name = ""
    cur_lines = []
    sec_pat = re.compile(r"^\s*\[([^\[\]]+)\]\s*$")
    for line in lines:
        m = sec_pat.match(line)
        if m:
            blocks.append([cur_name, cur_lines])
            cur_name = m.group(1).strip()
            cur_lines = [line]
        else:
            cur_lines.append(line)
    blocks.append([cur_name, cur_lines])

    top_block = next(b for b in blocks if b[0] == "")
    for rk in top_remove:
        remove_section_key(top_block[1], rk)
    for k, v in top_updates:
        set_section_key(top_block[1], k, f"{k} = {v}")

    def find_block(name):
        return next((b for b in blocks if b[0] == name), None)

    for sec, pairs in section_updates:
        blk = find_block(sec)
        if blk is None:
            blk = [sec, ["", f"[{sec}]"]]
            auth_blk = find_block("auth")
            if auth_blk is not None:
                blocks.insert(blocks.index(auth_blk), blk)
            else:
                blocks.append(blk)
        for rk in section_remove.get(sec, []):
            remove_section_key(blk[1], rk)
        for k, v in pairs:
            set_section_key(blk[1], k, v if k == "stopwords" else f"{k} = {v}")

    auth_blk = find_block("auth")
    if auth_blk is None:
        blocks.append(["auth", ["", "[auth]", "secure_cookie = false"]])
    else:
        blocks.remove(auth_blk)
        blocks.append(auth_blk)

    return "\n".join(line for _, blines in blocks for line in blines) + "\n"


if config_path.exists():
    mode = "updated"
    rendered = update_existing(config_path.read_text(encoding="utf-8"))
else:
    mode = "created"
    rendered = build_fresh()

try:
    import tomllib
    tomllib.loads(rendered)
except ModuleNotFoundError:
    pass

if dry_run:
    print(f"[DryRun] Hedef: {config_path} ({mode}, embedding={embedding}, stock_upstream={stock_upstream})")
    sys.stdout.write(rendered)
    sys.exit(0)

config_path.parent.mkdir(parents=True, exist_ok=True)
if mode == "updated":
    stamp = datetime.datetime.now().strftime("%Y%m%d-%H%M%S")
    bak_path = config_path.with_name(f"{config_path.name}.bak-tr-{stamp}")
    shutil.copy2(config_path, bak_path)
    print(f"Yedek alındı: {bak_path}")

tmp_path = config_path.with_name(f"{config_path.name}.tmp.{os.getpid()}")
tmp_path.write_text(rendered, encoding="utf-8")
os.replace(tmp_path, config_path)
print(f"Türkçe ön ayarı uygulandı ({mode}): {config_path}")
PY

if [ "$PULL_OLLAMA" -eq 1 ] && [ "$EMBEDDING" = "bge-m3" ]; then
    if command -v ollama >/dev/null 2>&1; then
        printf 'Ollama bge-m3 modeli çekiliyor...\n'
        ollama pull bge-m3
    else
        printf 'Uyarı: ollama komutu bulunamadı; kurduktan sonra `ollama pull bge-m3` çalıştırın.\n' >&2
    fi
fi

cat <<EOF

Sonraki adımlar:
  1. (bge-m3 kullanıyorsanız) ollama pull bge-m3
  2. ai-memory status
  3. ai-memory doctor
  4. Mevcut sayfaları yeni gömme modeliyle güncellemek için: ai-memory reembed
EOF
