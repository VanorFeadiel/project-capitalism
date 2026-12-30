"""Makes harness.py from the nutrition mod's test harness (only read, never changed), plus: a script that runs before the
client Lua, all of the game's and the mod's client Lua, then the test. usage: make_harness.py <original> <new>"""
import sys
h = open(sys.argv[1], encoding="utf8").read()
def swap(a, b):
    global h
    assert h.count(a) == 1, "not found once: " + a
    h = h.replace(a, b)
run = 'stat(LM, "RunLua", f"({S})L{J}Object;"); op(0x57)'
swap("arg(3); " + run, "arg(3); " + run + '; ldc("client"); stat(LM, "LoadDirBase", f"({S})V"); arg(4); ' + run)
swap('call(SM, "hasLoadErrors", "()Z"); call(PS, "println", "(Z)V")', 'call(SM, "hasLoadErrors", "()Z"); call(PS, "println", "(Z)V"); jmp(0xa7, "end")')
open(sys.argv[2], "w", encoding="utf8").write(h)
