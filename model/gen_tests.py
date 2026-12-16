"""Generate test directories for tb/tb_program.sv from the reference model.

    python3 model/gen_tests.py [outdir]      (default: tests/)
"""
import os
import random
import sys

from isa_model import COURSE_PROGRAM, INIT_MEM, MEM_WORDS, NUM_REGS, OP, Machine

STOP = 0xFF000000


def inst(op, dest, s1, s2):
    return (OP[op] << 24) | (dest << 16) | (s1 << 8) | s2


def write_test(root, name, program, mem=INIT_MEM):
    m = Machine(mem).run(program)
    d = os.path.join(root, name)
    os.makedirs(d, exist_ok=True)
    put = lambda f, words, w: open(os.path.join(d, f), "w").write(
        "".join(f"{x:0{w}x}\n" for x in words))
    put("prog.hex", (program + [STOP] * 13)[:13], 8)
    put("mem_init.hex", list(mem) + [0] * (MEM_WORDS - len(mem)), 64)
    put("exp_mem.hex", m.mem, 64)
    put("exp_reg.hex", m.reg, 64)


def main(root):
    T = {}
    # 1. The course program, unchanged.
    T["course_program"] = COURSE_PROGRAM

    # 2. Directed tests for the bugs found in v1.
    p = list(COURSE_PROGRAM); p[5] = inst("MScaleImm", 0x11, 0x03, 3)
    T["bug_scaleimm_uses_immediate"] = p
    T["bug_int_src2_from_register"] = [
        inst("Iadd", 0x10, 0x0A, 0x0B),          # reg0 = 7 + 0xC
        inst("Iadd", 0x0D, 0x0A, 0x10),          # mem13 = 7 + reg0
        STOP]
    T["bug_matrix_src2_from_register"] = [
        inst("MAdd", 0x11, 0x00, 0x01),          # reg1 = m0 + m1
        inst("MSub", 0x02, 0x00, 0x11),          # mem2 = m0 - reg1
        STOP]

    # 3. One test per opcode, memory operands only.
    for op in ["MMult1", "MAdd", "MSub", "MTranspose", "Iadd", "Isub", "Imult", "Idiv"]:
        T[f"op_{op}"] = [inst(op, 0x05, 0x00, 0x01), STOP]
    T["op_MScale"] = [inst("MScale", 0x05, 0x00, 0x0A), STOP]
    T["op_MScaleImm"] = [inst("MScaleImm", 0x05, 0x01, 5), STOP]
    T["op_Idiv_by_zero"] = [inst("Idiv", 0x05, 0x0B, 0x0C), STOP]

    # 4. Features added in v2.
    T["v2_MMult2_4x2_by_2x4"] = [inst("MMult2", 0x05, 0x00, 0x01), STOP]
    T["v2_MMult3_2x4_by_4x2"] = [inst("MMult3", 0x05, 0x00, 0x01), STOP]

    # 5. Every internal register as destination and source.
    T["regs_all_four"] = [inst("MAdd", 0x10 + r, 0x00, 0x01) for r in range(4)] + [
        inst("MSub", 0x02 + r, 0x10 + r, 0x10 + (r + 1) % 4) for r in range(4)] + [STOP]

    for name, prog in T.items():
        write_test(root, name, prog)

    # 5b. Divider edge cases (v3 multi-cycle divider): mem[n] low 16 bits.
    div_mem = [0xFFFF, 3, 1, 0x8000, 0x1234, 0x1234, 7, 0xFFFE] + [0] * 6
    write_test(root, "div_edge_cases", [
        inst("Idiv", 0x08, 0x00, 0x01),          # 0xFFFF / 3
        inst("Idiv", 0x09, 0x00, 0x02),          # 0xFFFF / 1
        inst("Idiv", 0x0A, 0x02, 0x03),          # 1 / 0x8000 -> 0
        inst("Idiv", 0x0B, 0x04, 0x05),          # x / x -> 1
        inst("Idiv", 0x0C, 0x07, 0x06),          # 0xFFFE / 7
        inst("Idiv", 0x0D, 0x00, 0x00),          # 0xFFFF / 0xFFFF
        inst("Idiv", 0x10, 0x00, 0x09),          # 0xFFFF / mem9 (result of step 2)
        STOP], div_mem)

    # 6. Random programs over random data (fixed seed so runs are repeatable).
    rng = random.Random(4353)
    ops = [o for o in OP if o != "Stop"]
    operand = lambda: rng.choice([rng.randrange(MEM_WORDS), 0x10 + rng.randrange(NUM_REGS)])
    for n in range(25):
        mem = [rng.getrandbits(256) for _ in range(MEM_WORDS)]
        prog = []
        for _ in range(rng.randint(3, 12)):
            op = rng.choice(ops)
            s2 = rng.randrange(256) if op == "MScaleImm" else operand()
            prog.append(inst(op, operand(), operand(), s2))
        write_test(root, f"random_{n:02d}", prog + [STOP], mem)

    print(f"wrote {len(T) + 26} tests to {root}/")


if __name__ == "__main__":
    main(sys.argv[1] if len(sys.argv) > 1 else "tests")
