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
