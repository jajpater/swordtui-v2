from __future__ import annotations
from typing import NamedTuple

class VerseSegment(NamedTuple):
    book: str
    chapter: int
    verse: int
    text: str
