from sword_tui import __version__
from sword_tui.keymap import KEYMAP

def test_version_and_keys():
    assert isinstance(__version__, str)
    for k in ["book_picker", "quick_jump", "live_step_filter"]:
        assert k in KEYMAP
