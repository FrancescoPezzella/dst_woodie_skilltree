# /// script
# requires-python = ">=3.12,<3.14"
# dependencies = ["lupa"]
# ///
"""Test runner for the mod. Usage, from the mod folder:

    uv run tests/run.py              run all tests
    uv run tests/run.py --snapshot   record the current behavior again

The tests run in Lua 5.1 and read vanilla code straight from scripts.zip.
If the mod is not inside the DST mods folder, set DST_SCRIPTS to the path of scripts.zip.
"""
import difflib
import os
import re
import struct
import subprocess
import sys
import zipfile
from pathlib import Path

import lupa.lua51 as lupa

TESTS = Path(__file__).resolve().parent
MOD = TESTS.parent
ZIP = Path(os.environ.get("DST_SCRIPTS", MOD.parent.parent / "data/databundles/scripts.zip"))
SNAPSHOT = TESTS / "snapshot.txt"
ENCODING = "latin-1"  # preserves every byte, even in odd vanilla strings

vanilla = zipfile.ZipFile(ZIP)
vanilla_names = set(vanilla.namelist())

# Exact case matters: Linux servers are strict about it, Windows is not.
mod_files = set(
    subprocess.run(
        ["git", "ls-files", "-co", "--exclude-standard"],
        cwd=MOD, check=True, capture_output=True, text=True,
    ).stdout.splitlines()
)


def read_mod(path):
    if path not in mod_files or not (MOD / path).is_file():
        return None
    return (MOD / path).read_bytes().decode(ENCODING).replace("\r\n", "\n")


def read_vanilla(path):
    return vanilla.read(path).decode(ENCODING) if path in vanilla_names else None


def new_lua():
    lua = lupa.LuaRuntime(encoding=ENCODING)
    g = lua.globals()
    g.read_mod, g.read_vanilla = read_mod, read_vanilla
    lua.execute(read_mod("tests/environment.lua"))
    return lua


# --- Extracting globals from Lua 5.1 bytecode -------------------------------------

class Bytecode:
    """Parses string.dump output and collects the globals that are read and written."""

    def __init__(self, data):
        self.data, self.pos = data, 12
        self.int_size, self.size_t = data[7], data[8]
        self.reads, self.writes = {}, set()
        self.function()

    def take(self, n):
        self.pos += n
        return self.data[self.pos - n:self.pos]

    def number(self, size=None):
        return int.from_bytes(self.take(size or self.int_size), "little")

    def string(self):
        return self.take(self.number(self.size_t))[:-1].decode(ENCODING)

    def function(self):
        self.string()
        self.number(), self.number()
        self.take(4)
        code = struct.unpack("<%dI" % (n := self.number()), self.take(4 * n))
        constants = []
        for _ in range(self.number()):
            kind = self.number(1)
            constants.append(
                self.number(1) if kind == 1 else self.take(8) if kind == 3
                else self.string() if kind == 4 else None)
        for _ in range(self.number()):
            self.function()
        lines = [self.number() for _ in range(self.number())]
        for _ in range(self.number()):
            self.string(), self.number(), self.number()
        for _ in range(self.number()):
            self.string()
        for i, instruction in enumerate(code):
            opcode, index = instruction & 0x3F, instruction >> 14
            if opcode == 5:  # GETGLOBAL
                self.reads.setdefault(constants[index], lines[i])
            elif opcode == 7:  # SETGLOBAL
                self.writes.add(constants[index])


def test_globals():
    """Every global must exist in the environment the file runs in."""
    lua = lupa.LuaRuntime(encoding=None)
    dump = lua.eval("function(s, n) return string.dump(assert(loadstring(s, n))) end")
    code = {p: Bytecode(dump((MOD / p).read_bytes(), p.encode()))
            for p in sorted(mod_files)
            if p.endswith(".lua") and not p.startswith("tests/") and p != "modinfo.lua"
            and (MOD / p).is_file()}

    mod_env = set(re.findall(r"env\.(\w+)\s*=", read_vanilla("scripts/modutil.lua")))
    mods = read_vanilla("scripts/mods.lua")
    start = mods.index("local env =")
    mod_env |= set(re.findall(r"^\s*(\w+)\s*=", mods[start:mods.index("env.env = env")], re.M))
    mod_env |= {"modimport", "env"}
    for p, b in code.items():
        if not p.startswith("scripts/"):
            mod_env |= b.writes

    game_env = set("STRINGS TUNING ipairs pairs require string".split())

    errors = []
    for p, b in code.items():
        in_game_env = p.startswith("scripts/")
        errors += [f"{p}:{line}: unknown global '{n}'" for n, line in b.reads.items()
                   if n not in (game_env if in_game_env else mod_env)]
        if in_game_env:
            errors += [f"{p}: writes global '{n}' (missing local?)" for n in b.writes]
    assert not errors, "\n".join(errors)


def test_snapshot():
    """Strings, tuning, assets, hooks, actions and the tree stay the same."""
    new = new_lua().eval("snapshot()")
    if "--snapshot" in sys.argv:
        SNAPSHOT.write_bytes(new.encode(ENCODING))
    old = SNAPSHOT.read_bytes().decode(ENCODING).replace("\r\n", "\n")
    diff = list(difflib.unified_diff(
        old.splitlines(), new.splitlines(), "recorded", "now", lineterm="", n=0))
    assert not diff, "\n".join(diff)


def main():
    tests = [("globals", test_globals), ("snapshot", test_snapshot)]
    for path in sorted(TESTS.glob("test_*.lua")):
        try:
            lua = new_lua()
        except lupa.LuaError as error:
            def test_load(error=error):
                raise error
            tests.append((f"{path.stem[5:]}: load mod", test_load))
            continue
        for name, fn in sorted(lua.execute(read_mod(f"tests/{path.name}")).items()):
            tests.append((f"{path.stem[5:]}: {name}", fn))
    failed = 0
    for name, fn in tests:
        try:
            fn()
            print("  OK    ", name)
        except (AssertionError, lupa.LuaError) as error:
            failed += 1
            print("  FAIL  ", name, "\n          " + str(error).replace("\n", "\n          "))
    print(f"\n{len(tests) - failed} passed, {failed} failed")
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
