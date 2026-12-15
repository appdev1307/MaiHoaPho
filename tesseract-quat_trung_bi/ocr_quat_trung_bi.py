#!/usr/bin/env python3
"""
OCR for the scanned book "Quất Trung Bí" (Quat_trung_bi.pdf) + draft game extraction.

Step 1 - OCR (resumable, one output file per page):
    python3 ocr_quat_trung_bi.py ocr --backend ollama --pages 14-30
    python3 ocr_quat_trung_bi.py ocr --backend hf     --pages 14-190      # NVIDIA GPU (Kaggle/Colab)
    python3 ocr_quat_trung_bi.py ocr --backend tesseract --pages 14-30    # baseline, needs 'vie' data

Step 2 - Extract move sequences into DRAFT game files (app format):
    python3 ocr_quat_trung_bi.py extract --backend ollama

Backends
    ollama     DeepSeek-OCR via a local Ollama server (works on Mac, no NVIDIA GPU needed).
               Setup: install Ollama >= 0.13, then `ollama pull deepseek-ocr`.
    hf         DeepSeek-OCR 2 via Hugging Face transformers. Needs an NVIDIA GPU + CUDA.
               flash-attn needs an Ampere+ GPU (A100, L4, RTX 30xx...). On T4 / P100
               (free Kaggle/Colab) use --attn eager.
    tesseract  Classic Tesseract with Vietnamese data (brew install tesseract-lang).

Outputs (under --out, default ./ocr_out)
    images/page_014.png            rendered pages (cached)
    <backend>/page_014.md          OCR text of one page
    <backend>/all_pages.md         all pages joined, with page markers
    <backend>/report.txt           pages that look broken (empty / repetition loop)
    <backend>/drafts/...           draft game files (extract step) - REVIEW BEFORE USE

The drafts are a starting point only: variations written as prose in the book,
"Xt/Xs/Pt/Ps" (front/rear piece) notation and OCR mistakes still need a human check.
"""

import argparse
import base64
import json
import os
import re
import sys
import time
import urllib.request
from pathlib import Path

PDF_DEFAULT = "./Quat_trung_bi.pdf"

PROMPT_FREE = "Free OCR."
PROMPT_MARKDOWN = "<|grounding|>Convert the document to markdown."


# ----------------------------------------------------------------------------
# Page rendering
# ----------------------------------------------------------------------------

def parse_pages(spec, total):
    """'14-30,45,50-52' -> [14..30, 45, 50, 51, 52] (1-based, clipped to total)."""
    pages = []
    for part in spec.split(","):
        part = part.strip()
        if not part:
            continue
        if "-" in part:
            a, b = part.split("-", 1)
            pages.extend(range(int(a), int(b) + 1))
        else:
            pages.append(int(part))
    return [p for p in sorted(set(pages)) if 1 <= p <= total]


def pdf_page_count(pdf):
    from pdf2image import pdfinfo_from_path
    return int(pdfinfo_from_path(pdf)["Pages"])


def render_page(pdf, page, dpi, images_dir):
    """Render one page to PNG (cached). Returns the image path."""
    from pdf2image import convert_from_path
    images_dir.mkdir(parents=True, exist_ok=True)
    path = images_dir / f"page_{page:03d}.png"
    if not path.exists():
        img = convert_from_path(pdf, dpi=dpi, first_page=page, last_page=page)[0]
        img.save(path, "PNG")
    return path


# ----------------------------------------------------------------------------
# OCR backends
# ----------------------------------------------------------------------------

class OllamaBackend:
    """DeepSeek-OCR served by Ollama (http://localhost:11434)."""

    def __init__(self, args):
        self.url = args.ollama_url.rstrip("/") + "/api/generate"
        self.model = args.ollama_model
        self.prompt = PROMPT_MARKDOWN if args.markdown else PROMPT_FREE
        self.timeout = args.timeout

    def ocr(self, image_path):
        payload = {
            "model": self.model,
            "prompt": self.prompt,
            "images": [base64.b64encode(image_path.read_bytes()).decode("ascii")],
            "stream": False,
            "options": {"temperature": 0},
        }
        req = urllib.request.Request(self.url, data=json.dumps(payload).encode("utf-8"),
                                     headers={"Content-Type": "application/json"})
        with urllib.request.urlopen(req, timeout=self.timeout) as resp:
            return json.loads(resp.read().decode("utf-8")).get("response", "")


class HFBackend:
    """DeepSeek-OCR 2 with Hugging Face transformers (NVIDIA GPU)."""

    def __init__(self, args):
        import torch
        from transformers import AutoModel, AutoTokenizer
        if not torch.cuda.is_available():
            sys.exit("hf backend needs an NVIDIA GPU with CUDA (use --backend ollama on a Mac)")
        self.torch = torch
        name = args.hf_model
        self.tokenizer = AutoTokenizer.from_pretrained(name, trust_remote_code=True)
        attn = "flash_attention_2" if args.attn == "flash" else "eager"
        model = AutoModel.from_pretrained(name, _attn_implementation=attn,
                                          trust_remote_code=True, use_safetensors=True)
        dtype = torch.bfloat16 if torch.cuda.is_bf16_supported() else torch.float16
        self.model = model.eval().cuda().to(dtype)
        self.prompt = "<image>\n" + (PROMPT_MARKDOWN if args.markdown else PROMPT_FREE)
        self.tmp = Path(args.out) / "hf_tmp"

    def ocr(self, image_path):
        work = self.tmp / image_path.stem
        work.mkdir(parents=True, exist_ok=True)
        res = self.model.infer(self.tokenizer, prompt=self.prompt, image_file=str(image_path),
                               output_path=str(work), base_size=1024, image_size=768,
                               crop_mode=True, save_results=True)
        if isinstance(res, str) and res.strip():
            return res
        # Some versions only write the result to <output_path>/result.mmd
        for name in ("result.mmd", "result.md"):
            f = work / name
            if f.exists():
                return f.read_text(encoding="utf-8")
        return ""


class TesseractBackend:
    def __init__(self, args):
        import pytesseract
        self.pt = pytesseract
        self.lang = args.tesseract_lang

    def ocr(self, image_path):
        from PIL import Image
        return self.pt.image_to_string(Image.open(image_path), lang=self.lang)


BACKENDS = {"ollama": OllamaBackend, "hf": HFBackend, "tesseract": TesseractBackend}


def clean_ocr_text(text):
    """Remove DeepSeek grounding tags and hyphenated line breaks."""
    text = re.sub(r"<\|ref\|>(.*?)<\|/ref\|>", r"\1", text)
    text = re.sub(r"<\|det\|>.*?<\|/det\|>", "", text, flags=re.S)
    text = text.replace("-\n", "")
    return text.strip() + "\n"


def looks_broken(text):
    """Empty output, or the same line repeated many times (known model failure)."""
    lines = [l.strip() for l in text.splitlines() if l.strip()]
    if len(lines) < 2:
        return "empty or almost empty"
    counts = {}
    for l in lines:
        counts[l] = counts.get(l, 0) + 1
    line, n = max(counts.items(), key=lambda kv: kv[1])
    if n >= 8 and n > len(lines) * 0.3:
        return f"repetition: {n}x '{line[:40]}'"
    return None


def cmd_ocr(args):
    pdf = args.pdf
    if not os.path.exists(pdf):
        sys.exit(f"PDF not found: {pdf}")
    total = pdf_page_count(pdf)
    pages = parse_pages(args.pages, total) if args.pages else list(range(1, total + 1))
    out = Path(args.out)
    images_dir = out / "images"
    text_dir = out / args.backend
    text_dir.mkdir(parents=True, exist_ok=True)

    backend = BACKENDS[args.backend](args)
    problems = []
    t0 = time.time()
    for i, page in enumerate(pages, 1):
        target = text_dir / f"page_{page:03d}.md"
        if target.exists() and not args.force:
            print(f"[{i}/{len(pages)}] page {page}: already done")
            continue
        img = render_page(pdf, page, args.dpi, images_dir)
        try:
            text = clean_ocr_text(backend.ocr(img))
        except Exception as e:  # keep going, report at the end
            problems.append((page, f"error: {e}"))
            print(f"[{i}/{len(pages)}] page {page}: ERROR {e}")
            continue
        target.write_text(text, encoding="utf-8")
        issue = looks_broken(text)
        if issue:
            problems.append((page, issue))
        print(f"[{i}/{len(pages)}] page {page}: {len(text)} chars"
              + (f"  <-- {issue}" if issue else "") + f"  ({time.time() - t0:.0f}s)")

    # Join all available pages (in page order)
    parts = []
    for f in sorted(text_dir.glob("page_*.md")):
        parts.append(f"\n\n--------------------------\n{f.stem}\n--------------------------\n")
        parts.append(f.read_text(encoding="utf-8"))
    (text_dir / "all_pages.md").write_text("".join(parts), encoding="utf-8")

    report = text_dir / "report.txt"
    report.write_text("".join(f"page {p}: {msg}\n" for p, msg in problems) or "no problems\n",
                      encoding="utf-8")
    print(f"\nDone. Text: {text_dir}/all_pages.md   Problems: {len(problems)} (see {report})")


# ----------------------------------------------------------------------------
# Move extraction (draft game files)
# ----------------------------------------------------------------------------

# One move: piece + (file | t/s marker) + direction + number, e.g. P2-5, M8.7, X9/1, Tg5-6, Xt.1, Ps-4
MOVE_RE = re.compile(r"(Tg|[XMTSPBC])([tsgTS]|[1-9lI])?\s?([.\-/–—−])\s?([1-9lI])")
NUM_RE = re.compile(r"(\d{1,2})\s?\.(\.\.?)?\s?")           # "7." red move,  "7..." / "7.." black move
# "CỤC 12" heading: number on the SAME line (a title ending with "...CỤC" is followed by moves "1.")
CUC_RE = re.compile(r"C ?Ụ ?C[ \t]*(\d{1,2})")
BIEN_RE = re.compile(r"\(\s*bi[eêếệ]n\s*(\d{1,2})\s*\)", re.I)


def norm_move(m):
    piece, mark, sep, dest = m.groups()
    fix = {"l": "1", "I": "1"}
    sep = {"–": "-", "—": "-", "−": "-"}.get(sep, sep)
    dest = fix.get(dest, dest)
    if piece == "B":            # book uses B (Binh), the app uses C (Chốt)
        piece = "C"
    if mark is None:
        mark = ""
    elif mark in fix:
        mark = fix[mark]
    else:
        mark = mark.lower()     # t / s / g = front / rear / middle piece
    return f"{piece}{mark}{sep}{dest}"


def needs_check(move):
    # Front/rear notation (Xt, Ps...) must be converted to the app's "(T)/(S)" form by hand
    # "Xt.1", "Ps-4": a t/s/g mark right before the direction sign ("Tg5-6" is the King, not a mark)
    return bool(re.match(r"(Tg|[XMTSPC])[tsg][.\-/]", move))


WORD_RE = re.compile(r"[A-Za-zÀ-ỹĐđ]{3,}")


def tokenize(text):
    """Yield tokens in reading order:
       ('cuc', n) | ('bien', n) | ('num', n, side) | ('move', str, attached)
    attached = False when real words (commentary) stand between this move and the
    previous token: such moves belong to prose, not to the numbered sequence."""
    pattern = re.compile("|".join([
        r"(?P<cuc>" + CUC_RE.pattern + r")",
        r"(?P<bien>" + BIEN_RE.pattern + r")",
        r"(?P<num>(?<![\d.])\d{1,2}\s?\.(?:\.\.?)?)(?=\s?(?:Tg|[XMTSPBC]))",
        r"(?P<move>" + MOVE_RE.pattern + r")",
    ]))
    last_end = 0
    for m in pattern.finditer(text):
        gap = text[last_end:m.start()]
        last_end = m.end()
        if m.group("cuc"):
            yield ("cuc", int(re.search(r"\d+", m.group("cuc")).group()))
        elif m.group("bien"):
            yield ("bien", int(re.search(r"\d+", m.group("bien")).group()))
        elif m.group("num"):
            raw = m.group("num")
            n = int(re.match(r"\d+", raw).group())
            side = 1 if raw.count(".") >= 2 else 0       # 0 = first player, 1 = second player
            yield ("num", n, side)
        else:
            attached = WORD_RE.search(gap) is None
            yield ("move", norm_move(MOVE_RE.match(m.group("move"))), attached)


def write_draft(path, cuc, bien, line, page, prose_skipped):
    rows = []
    for n in sorted(line):
        a, b = line[n]
        rows.append(f"{n}. {a or '?'} {b or ''}".rstrip())
    flags = [mv for pair in line.values() for mv in pair if mv and needs_check(mv)]
    header = [f"DRAFT - CỤC {cuc} - biến {bien} - from page {page}",
              "Check every move against the book before use."]
    if flags:
        header.append("Front/rear notation to convert to (T)/(S): " + ", ".join(sorted(set(flags))))
    if prose_skipped:
        header.append(f"INCOMPLETE: {prose_skipped} move(s) written as prose before this marker were "
                      "not added - complete the line by hand from the book.")
    path.write_text("\n".join(header) + "\n\n" + path.stem + "\n\nStart\n" + "\n".join(rows)
                    + "\n\nEnd\n", encoding="utf-8")


def cmd_extract(args):
    text_dir = Path(args.out) / args.backend
    pages = sorted(text_dir.glob("page_*.md"))
    if not pages:
        sys.exit(f"No OCR pages in {text_dir}. Run the 'ocr' step first.")
    drafts = text_dir / "drafts"
    drafts.mkdir(exist_ok=True)

    cuc = 0
    line = {}               # move number -> [first player move, second player move]
    pos = None              # (number, side) of the next move to fill; None = sequence ended
    prose_skipped = 0       # moves seen in commentary since the last numbered fragment
    written = 0
    segments = []           # numbered fragments, for a human-readable overview

    for f in pages:
        page = int(re.search(r"\d+", f.stem).group())
        for tok in tokenize(f.read_text(encoding="utf-8")):
            kind = tok[0]
            if kind == "cuc":
                cuc, line, pos, prose_skipped = tok[1], {}, None, 0
                segments.append(f"\n=== CỤC {cuc} (page {page}) ===")
            elif kind == "num":
                n, side = tok[1], tok[2]
                # A numbered fragment branches from the current line at (n, side):
                # keep moves before n, and the first player's move n when it starts at "n..."
                old = line.get(n)
                line = {k: list(v) for k, v in line.items() if k < n}
                if side == 1:
                    line[n] = [old[0] if old else None, None]
                pos = (n, side)
                prose_skipped = 0
                segments.append(f"[p{page}] {n}{'...' if side else '.'}")
            elif kind == "move":
                if pos is None or not tok[2]:
                    pos = None              # commentary started: the numbered sequence ended
                    prose_skipped += 1
                    continue
                n, side = pos
                pair = line.setdefault(n, [None, None])
                pair[side] = tok[1]
                pos = (n, 1) if side == 0 else (n + 1, 0)
                segments[-1] += " " + tok[1]
            elif kind == "bien" and cuc and line:
                path = drafts / f"cuc_{cuc:02d}_bien_{tok[1]:02d}"
                write_draft(path, cuc, tok[1], line, page, prose_skipped)
                written += 1

    (drafts / "_segments.txt").write_text("\n".join(segments) + "\n", encoding="utf-8")
    print(f"{written} draft files in {drafts}  (overview: {drafts / '_segments.txt'})")


# ----------------------------------------------------------------------------

def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    sub = ap.add_subparsers(dest="cmd", required=True)

    def common(p):
        p.add_argument("--backend", choices=BACKENDS.keys(), default="ollama")
        p.add_argument("--out", default="./ocr_out")

    p = sub.add_parser("ocr", help="OCR pages of the PDF")
    common(p)
    p.add_argument("--pdf", default=PDF_DEFAULT)
    p.add_argument("--pages", help="e.g. 14-30,45 (default: all)")
    p.add_argument("--dpi", type=int, default=300)
    p.add_argument("--force", action="store_true", help="redo pages that are already done")
    p.add_argument("--markdown", action="store_true", help="markdown prompt instead of 'Free OCR.'")
    p.add_argument("--timeout", type=int, default=600)
    p.add_argument("--ollama-url", default="http://localhost:11434")
    p.add_argument("--ollama-model", default="deepseek-ocr")
    p.add_argument("--hf-model", default="deepseek-ai/DeepSeek-OCR-2")
    p.add_argument("--attn", choices=["flash", "eager"], default="flash")
    p.add_argument("--tesseract-lang", default="vie")
    p.set_defaults(func=cmd_ocr)

    p = sub.add_parser("extract", help="build draft game files from OCR text")
    common(p)
    p.set_defaults(func=cmd_extract)

    args = ap.parse_args()
    args.func(args)


if __name__ == "__main__":
    main()
