"""How heavy one look at a full hall is: python tools/bench.py [another build of the farm]"""
import pathlib, sys, time
sys.argv, extra = [sys.argv[0], str(pathlib.Path(__file__).resolve().parent.parent)], sys.argv[1:]
import test
def bench(path):
    L = test.LuaRuntime(unpack_returned_tuples=True); G = L.globals()
    G.SECT = test.plain(pathlib.Path(path).read_text(encoding="utf-8")); G.realclock = time.perf_counter
    head = (test.root/"tools/mock.lua").read_text(encoding="utf-8").split("\nlocal n = 0\n")[0]
    L.execute(head.replace("local clock = 100", "clock = 100", 1).replace("local DATA =", "DATA =", 1) + "\n" + (test.root/"tools/bench.lua").read_text(encoding="utf-8"))
    return G.COST
if __name__ == "__main__": bench(extra[0] if extra else test.root/"local/buildai.lua")
