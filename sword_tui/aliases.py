from __future__ import annotations
from .canon import resolve_alias as _resolve_alias

def resolve_alias(alias: str) -> str | None:
    return _resolve_alias(alias)
