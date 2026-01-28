from __future__ import annotations

def handle_command(cmd: str) -> str:
    cmd = cmd.strip()
    if cmd.startswith(":export"):
        return "Export stub: not yet implemented"
    return f"Unknown command: {cmd}"
