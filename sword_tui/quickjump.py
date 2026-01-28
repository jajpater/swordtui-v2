from __future__ import annotations
from typing import Tuple
from .canon import resolve_alias, chapter_count

def parse_quickjump(s: str) -> Tuple[str, int, int]:
    """Converteer bv. "ps 23 4" naar ("Psalmen", 23, 4)."""
    parts = [p for p in s.strip().replace(":", " ").split() if p]
    if not parts:
        raise ValueError("Lege invoer")
    book = resolve_alias(parts[0]) or parts[0]
    ch = 1
    vs = 1
    if len(parts) >= 2 and parts[1].isdigit():
        ch = max(1, int(parts[1]))
    if len(parts) >= 3 and parts[2].isdigit():
        vs = max(1, int(parts[2]))
    max_ch = chapter_count(book)
    if ch > max_ch:
        ch = max_ch
    return (book, ch, vs)
