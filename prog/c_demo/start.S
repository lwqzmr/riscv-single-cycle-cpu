    .section .text.init
    .globl _start
_start:
    addi sp, x0, 0x3FC   /* 栈顶指向 dmem 末尾（256 字 = 1024 B） */
    jal  ra, main        /* 调用 main()，返回值在 a0 */
    ebreak               /* 触发 halt=1，冻结 PC 停机 */
