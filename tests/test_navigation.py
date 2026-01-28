from sword_tui.quickjump import parse_quickjump

def test_quickjump_basic():
    b, ch, vs = parse_quickjump("ps 23 4")
    assert (b, ch, vs) == ("Psalmen", 23, 4)

def test_quickjump_defaults():
    b, ch, vs = parse_quickjump("jn")
    assert (b, ch, vs) == ("Johannes", 1, 1)
