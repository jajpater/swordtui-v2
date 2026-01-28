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
