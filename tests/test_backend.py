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
