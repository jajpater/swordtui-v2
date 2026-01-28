from __future__ import annotations
from .canon import resolve_alias, chapter_count

class StepFilterState:
    def __init__(self):
        self.book: str | None = None
        self.chapter: int | None = None
        self.verse: int | None = None

    def set_book(self, token: str):
        self.book = resolve_alias(token) or token

    def set_chapter(self, token: str):
        if token.strip() == "":
            self.chapter = 1
        else:
            self.chapter = max(1, int(token))
        if self.book:
            self.chapter = min(self.chapter, chapter_count(self.book))

    def set_verse(self, token: str):
        self.verse = 1 if token.strip() == "" else max(1, int(token))
