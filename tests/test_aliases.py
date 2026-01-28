from sword_tui.canon import resolve_alias

def test_alias_examples():
    assert resolve_alias("ps") == "Psalmen"
    assert resolve_alias("gen") == "Genesis"
    assert resolve_alias("jn") == "Johannes"
