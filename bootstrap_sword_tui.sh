#!/usr/bin/env bash
set -euo pipefail

# Gebruik: bash bootstrap_sword_tui.sh
# Maakt de mapstructuur + bestanden voor het MVP.

ROOT_DIR="${PWD}"

echo "[+] Project root: ${ROOT_DIR}"
mkdir -p sword_tui tests

# ---------------- pyproject.toml ----------------
cat > pyproject.toml << 'EOF'
[build-system]
requires = ["setuptools", "wheel"]
build-backend = "setuptools.build_meta"

[project]
name = "sword-tui"
version = "0.1.0"
description = "TUI-frontend voor SWORD/Diatheke met vi-achtige navigatie"
authors = [{name = "You"}]
requires-python = ">=3.10"
dependencies = [
  "prompt_toolkit>=3.0.47",
]

[project.scripts]
sword-tui = "sword_tui.cli:main"
EOF

# ---------------- package files ----------------
cat > sword_tui/__init__.py << 'EOF'
__all__ = ["__version__"]
__version__ = "0.1.0"
EOF

cat > sword_tui/canon.py << 'EOF'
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
EOF

cat > sword_tui/types.py << 'EOF'
from __future__ import annotations
from typing import NamedTuple

class VerseSegment(NamedTuple):
    book: str
    chapter: int
    verse: int
    text: str
EOF

cat > sword_tui/backend.py << 'EOF'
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
EOF

cat > sword_tui/keymap.py << 'EOF'
KEYMAP = {
    "book_picker": "b",
    "quick_jump": ",",
    "live_step_filter": "/",
    "next_chapter": "]",
    "prev_chapter": "[",
    "next_book": "}",
    "prev_book": "{",
    "mark_set": "m",
    "mark_jump": "'",
    "range_start": "v",
    "yank": "y",
}
EOF

cat > sword_tui/aliases.py << 'EOF'
from __future__ import annotations
from .canon import resolve_alias as _resolve_alias

def resolve_alias(alias: str) -> str | None:
    return _resolve_alias(alias)
EOF

cat > sword_tui/quickjump.py << 'EOF'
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
EOF

cat > sword_tui/stepfilter.py << 'EOF'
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
EOF

cat > sword_tui/commands.py << 'EOF'
from __future__ import annotations

def handle_command(cmd: str) -> str:
    cmd = cmd.strip()
    if cmd.startswith(":export"):
        return "Export stub: not yet implemented"
    return f"Unknown command: {cmd}"
EOF

cat > sword_tui/ui.py << 'EOF'
from __future__ import annotations
from prompt_toolkit.application import Application
from prompt_toolkit.key_binding import KeyBindings
from prompt_toolkit.layout import Layout, HSplit, Window
from prompt_toolkit.widgets import TextArea
from prompt_toolkit.styles import Style

from .keymap import KEYMAP
from .canon import book_index, chapter_count, verses_in_chapter, resolve_alias
from .quickjump import parse_quickjump
from .stepfilter import StepFilterState
from .backend import DiathekeBackend

class State:
    def __init__(self):
        self.book = "Genesis"
        self.chapter = 1
        self.verse = 1
        self.module = "KJV"
        self.backend = DiathekeBackend(self.module)
        self.buffer_lines: list[str] = []

    def statusline(self) -> str:
        bidx = book_index(self.book)
        ch_total = chapter_count(self.book)
        v_total = verses_in_chapter(self.book, self.chapter)
        domain = "OT" if bidx <= 39 and bidx > 0 else ("NT" if bidx > 39 else "?")
        canon_str = f"{domain} {bidx}/39" if domain == "OT" else (f"{domain} {bidx-39}/27" if domain == "NT" else "")
        return f"{self.book} {self.chapter}:{self.verse}  |  {canon_str}  |  Hfst {self.chapter}/{ch_total}  |  Vers {self.verse}/{v_total}"

    def refresh_content(self):
        segs = self.backend.lookup(self.book, self.chapter, None)
        out = []
        for s in segs:
            out.append(f"{s.verse}. {s.text}")
        self.buffer_lines = out

def create_app() -> Application:
    state = State()
    kb = KeyBindings()

    body = TextArea(text="Welkom bij sword-tui (MVP)\n", focusable=True, scrollbar=True)
    status = TextArea(text=state.statusline(), height=1, style="class:status")

    style = Style.from_dict({
        "status": "reverse",
    })

    def redraw():
        status.text = state.statusline()

    # Book-Picker (MVP: prompts)
    @kb.add(KEYMAP["book_picker"])
    def _(event):
        from prompt_toolkit.shortcuts import input_dialog
        book = input_dialog(title="Book Picker", text="Filter/alias (bijv. ps, gen, jn):").run()
        if not book:
            return
        b = resolve_alias(book) or book
        ch = input_dialog(title=b, text="Hoofdstuk (default 1):").run() or "1"
        vs = input_dialog(title=f"{b} {ch}", text="Vers (default 1):").run() or "1"
        try:
            state.book = b
            state.chapter = max(1, int(ch))
            state.verse = max(1, int(vs))
            state.refresh_content()
            body.text = "\n".join(state.buffer_lines) + "\n"
            redraw()
        except Exception as e:
            body.text += f"\n[Book-Picker fout] {e}\n"

    # Quick-Jump ","
    @kb.add(KEYMAP["quick_jump"])
    def _(event):
        from prompt_toolkit.shortcuts import input_dialog
        s = input_dialog(title="Quick Jump", text="Bijv. 'ps 23 4' of 'jn 3 16':").run()
        if not s:
            return
        try:
            b, ch, vs = parse_quickjump(s)
            state.book, state.chapter, state.verse = b, ch, vs
            state.refresh_content()
            body.text = "\n".join(state.buffer_lines) + "\n"
            redraw()
        except Exception as e:
            body.text += f"\n[Quick-Jump fout] {e}\n"

    # Live Step Filter "/"
    @kb.add(KEYMAP["live_step_filter"])
    def _(event):
        from prompt_toolkit.shortcuts import input_dialog
        sf = StepFilterState()
        tok = input_dialog(title="Stap 1/3", text="Boek alias (bijv. Ge, Ps, Jn):").run()
        if not tok:
            return
        sf.set_book(tok)
        tok = input_dialog(title="Stap 2/3", text="Hoofdstuk (Enter = 1):").run() or ""
        sf.set_chapter(tok)
        tok = input_dialog(title="Stap 3/3", text="Vers (Enter = 1):").run() or ""
        sf.set_verse(tok)
        state.book = sf.book or state.book
        state.chapter = sf.chapter or state.chapter
        state.verse = sf.verse or state.verse
        state.refresh_content()
        body.text = "\n".join(state.buffer_lines) + "\n"
        redraw()

    # Volgend/vorig hoofdstuk
    @kb.add(KEYMAP["next_chapter"])
    def _(event):
        max_ch = chapter_count(state.book)
        if state.chapter < max_ch:
            state.chapter += 1
        state.refresh_content()
        body.text = "\n".join(state.buffer_lines) + "\n"
        redraw()

    @kb.add(KEYMAP["prev_chapter"])
    def _(event):
        if state.chapter > 1:
            state.chapter -= 1
        state.refresh_content()
        body.text = "\n".join(state.buffer_lines) + "\n"
        redraw()

    # Init inhoud
    try:
        state.refresh_content()
        body.text = "\n".join(state.buffer_lines) + "\n"
    except Exception as e:
        body.text += f"\n[Init fout] {e}\n"

    root = HSplit([body, Window(height=1, char="-"), status])
    app = Application(layout=Layout(root), key_bindings=kb, full_screen=False, style=style)
    return app

def main():
    app = create_app()
    app.run()

if __name__ == "__main__":
    main()
EOF

cat > sword_tui/cli.py << 'EOF'
from __future__ import annotations
import argparse
from .ui import create_app

def main():
    parser = argparse.ArgumentParser(description="sword-tui MVP")
    parser.add_argument("--module", default="KJV", help="Diatheke module, bv. KJV/HSV")
    parser.add_argument("--start", default="Genesis 1:1", help="Start referentie, bv. 'Ps 23:1'")
    _ = parser.parse_args()
    app = create_app()
    app.run()
EOF

# ---------------- tests ----------------
cat > tests/test_aliases.py << 'EOF'
from sword_tui.canon import resolve_alias

def test_alias_examples():
    assert resolve_alias("ps") == "Psalmen"
    assert resolve_alias("gen") == "Genesis"
    assert resolve_alias("jn") == "Johannes"
EOF

cat > tests/test_navigation.py << 'EOF'
from sword_tui.quickjump import parse_quickjump

def test_quickjump_basic():
    b, ch, vs = parse_quickjump("ps 23 4")
    assert (b, ch, vs) == ("Psalmen", 23, 4)

def test_quickjump_defaults():
    b, ch, vs = parse_quickjump("jn")
    assert (b, ch, vs) == ("Johannes", 1, 1)
EOF

cat > tests/test_backend.py << 'EOF'
import pytest
from sword_tui.backend import DiathekeBackend, parse_lookup_output

def test_diatheke_presence_or_fallback():
    b = DiathekeBackend("KJV")
    out = b.lookup_raw("John 3:16")
    assert isinstance(out, str)

@pytest.mark.parametrize("sample", [
    "John 3:16: For God so loved the world...",
    "16 For God so loved the world...",
])
def test_parse_samples(sample):
    segs = parse_lookup_output("Johannes", 3, sample)
    assert segs and segs[0].chapter == 3
EOF

cat > tests/test_ui_exists.py << 'EOF'
from sword_tui import __version__
from sword_tui.keymap import KEYMAP

def test_version_and_keys():
    assert isinstance(__version__, str)
    for k in ["book_picker", "quick_jump", "live_step_filter"]:
        assert k in KEYMAP
EOF

echo "[+] Klaar! Volgende stappen:"
echo "    1) python -m venv .venv && source .venv/bin/activate"
echo "    2) pip install -e ."
echo "    3) pytest -q"
echo "    4) sword-tui"

