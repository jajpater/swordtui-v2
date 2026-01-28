from __future__ import annotations

# Minimale canon + hoofdstukaantallen (demo/MVP). Breid later uit tot volledig 66.
CHAPTER_COUNTS = {
    "Genesis": 50,
    "Exodus": 40,
    "Psalmen": 150,
    "Johannes": 21,
    "Romeinen": 16,
}

BOOK_ORDER = [
    "Genesis",
    "Exodus",
    # ... (OT weggelaten voor MVP)
    "Psalmen",
    # ...
    "Johannes",
    # ...
    "Romeinen",
]

ALIAS_MAP = {
    "gen": "Genesis", "ge": "Genesis", "gn": "Genesis", "genesis": "Genesis",
    "ex": "Exodus", "exo": "Exodus", "exodus": "Exodus",
    "ps": "Psalmen", "psa": "Psalmen", "psalmen": "Psalmen", "psalms": "Psalmen",
    "jn": "Johannes", "jo": "Johannes", "joh": "Johannes", "john": "Johannes",
    "rom": "Romeinen", "romans": "Romeinen", "romeinen": "Romeinen",
}

OT_COUNT = 39
NT_COUNT = 27

def resolve_alias(alias: str) -> str | None:
    return ALIAS_MAP.get(alias.lower())

def book_index(name: str) -> int:
    try:
        return BOOK_ORDER.index(name) + 1
    except ValueError:
        return -1

def chapter_count(name: str) -> int:
    return CHAPTER_COUNTS.get(name, 1)

def verses_in_chapter(name: str, chapter: int) -> int:
    # MVP: dummy 6 verzen per hoofdstuk tenzij anders gespecificeerd
    if name == "Psalmen" and chapter == 23:
        return 6
    return 6
