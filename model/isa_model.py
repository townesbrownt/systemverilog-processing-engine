"""Reference model of the processing engine's instruction set.

This is the "golden" behavior the RTL is checked against. It defines what each
instruction *should* do, independent of how the hardware implements it.

Instruction word (32 bits):  opcode[31:24] | dest[23:16] | src1[15:8] | src2[7:0]
Operand byte: high nibble selects the unit, low nibble the index.
    0x0n -> main memory location n (n = 0..13)
    0x1n -> execution-unit internal register n (n = 0..3)
For MScaleImm the src2 byte is an 8-bit unsigned immediate, not an address.

Matrices are 4x4 of 16-bit unsigned elements packed into 256 bits:
element [i][j] lives at bits 16*(i*4+j) +: 16. Arithmetic wraps at 16 bits.
Non-square multiplies reuse the 4x4 grid:
    MMult2 (4x2 * 2x4 -> 4x4): uses columns 0-1 of src1 and rows 0-1 of src2.
    MMult3 (2x4 * 4x2 -> 2x2): uses rows 0-1 of src1 and columns 0-1 of src2;
                               result in the top-left 2x2, rest zero.
Integer ops use the low 16 bits of each operand; the 16-bit result is
zero-extended to 256 bits. Division by zero yields 0 (v2 also raises a flag).
"""

MASK16 = 0xFFFF
MEM_WORDS = 14
NUM_REGS = 4

OP = dict(MMult1=0x00, MMult2=0x01, MMult3=0x02, MAdd=0x03, MSub=0x04,
          MTranspose=0x05, MScale=0x06, MScaleImm=0x07,
          Iadd=0x10, Isub=0x11, Imult=0x12, Idiv=0x13, Stop=0xFF)


def unpack(word):
    return [[(word >> (16 * (i * 4 + j))) & MASK16 for j in range(4)] for i in range(4)]


def pack(m):
    w = 0
    for i in range(4):
        for j in range(4):
            w |= (m[i][j] & MASK16) << (16 * (i * 4 + j))
    return w


def matmul(a, b, rows, inner, cols):
    out = [[0] * 4 for _ in range(4)]
    for i in range(rows):
        for j in range(cols):
            out[i][j] = sum(a[i][k] * b[k][j] for k in range(inner)) & MASK16
    return out


def alu(op, x, y):
    """Return the 256-bit result of one operation on 256-bit operands."""
    if op >= 0x10:
        a, b = x & MASK16, y & MASK16
        r = {OP['Iadd']: a + b, OP['Isub']: a - b, OP['Imult']: a * b,
             OP['Idiv']: (a // b) if b else 0}[op]
        return r & MASK16
    A, B = unpack(x), unpack(y)
    if op == OP['MMult1']:
        R = matmul(A, B, 4, 4, 4)
    elif op == OP['MMult2']:
        R = matmul(A, B, 4, 2, 4)
    elif op == OP['MMult3']:
        R = matmul(A, B, 2, 4, 2)
    elif op == OP['MAdd']:
        R = [[A[i][j] + B[i][j] for j in range(4)] for i in range(4)]
    elif op == OP['MSub']:
        R = [[A[i][j] - B[i][j] for j in range(4)] for i in range(4)]
    elif op == OP['MTranspose']:
        R = [[A[j][i] for j in range(4)] for i in range(4)]
    elif op in (OP['MScale'], OP['MScaleImm']):
        s = B[0][0]
        R = [[A[i][j] * s for j in range(4)] for i in range(4)]
    else:
        raise ValueError(f"unknown opcode {op:#x}")
    return pack(R)


class Machine:
    def __init__(self, mem):
        self.mem = list(mem) + [0] * (MEM_WORDS - len(mem))
        self.reg = [0] * NUM_REGS

    def read(self, byte):
        unit, idx = byte >> 4, byte & 0xF
        return self.reg[idx] if unit == 1 else self.mem[idx]

    def write(self, byte, value):
        unit, idx = byte >> 4, byte & 0xF
        if unit == 1:
            self.reg[idx] = value
        else:
            self.mem[idx] = value

    def run(self, program):
        for inst in program:
            op, dest, s1, s2 = inst >> 24, (inst >> 16) & 0xFF, (inst >> 8) & 0xFF, inst & 0xFF
            if op == OP['Stop']:
                return self
            y = s2 if op == OP['MScaleImm'] else self.read(s2)
            self.write(dest, alu(op, self.read(s1), y))
        raise RuntimeError("program has no Stop instruction")


# Course-provided initial memory and program (params.vh / MainMem.sv)
INIT_MEM = [
    0x000900060008000d0008000300050009000B000900100007000c0005000e0006,
    0x0007000500070009000c0008000e000700100009000f0008000c000700090006,
    0, 0, 0, 0, 0, 0, 0, 0, 0x7, 0xc, 0, 0,
]
COURSE_PROGRAM = [0x03020001, 0x0603000A, 0x10100A0B, 0x04040300, 0x05050200,
                  0x07110308, 0x00060405, 0x120A0100, 0x11120A01, 0x130C120A,
                  0xFF000000]
