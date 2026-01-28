from __future__ import annotations
import shutil
import subprocess
from .types import VerseSegment

class DiathekeBackend:
    def __init__(self, module: str = "KJV"):
        self.module = module
        self.available = shutil.which("diatheke") is not None

    def lookup_raw(self, ref: str) -> str:
        if not self.available:
            # MVP fallback: synthetische tekst
            return f"{ref} — [Diatheke niet gevonden; demo-tekst]\n"
        p = subprocess.run(
            ["diatheke", "-b", self.module, "-k", ref],
            stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True
        )
        if p.returncode != 0:
            raise RuntimeError(p.stderr)
        return p.stdout

    def lookup(self, book: str, chapter: int, verse: int | None = None) -> list[VerseSegment]:
        ref = f"{book} {chapter}{(':'+str(verse)) if verse else ''}"
        raw = self.lookup_raw(ref)
        return parse_lookup_output(book, chapter, raw)

def parse_lookup_output(book: str, chapter: int, text: str) -> list[VerseSegment]:
    lines = [ln.strip() for ln in text.splitlines() if ln.strip()]
    segs: list[VerseSegment] = []
    for ln in lines:
        verse = None
        content = ln
        import re
        m = re.search(r"(\d+):(\d+)", ln)
        if m:
            ch = int(m.group(1))
            v = int(m.group(2))
            if ch == chapter:
                verse = v
                content = ln[m.end():].lstrip(" -:·")
        else:
            m2 = re.match(r"(\d+)\s*[-:·]?(.*)$", ln)
            if m2:
                verse = int(m2.group(1))
                content = m2.group(2).strip()
        if verse is None:
            continue
        segs.append(VerseSegment(book, chapter, verse, content or ln))
    if not segs:
        segs.append(VerseSegment(book, chapter, 1, "[demo-vers]"))
    return segs
