# 第二轮自检程序（汇编清单）—— 01 杨佳霖
# 认领指令：jalr + ecall / ebreak / fence
# 判据对应关系：
#   [边界1] jalr 目标地址奇数时最低位清零：(17+4)=21 -> &~1 -> 20(0x14)
#   [边界2] jalr 返回地址写回 PC+4（x2=0x08）；rd=x0 不写回
#   [边界3] ebreak 置 halt=1，PC 冻结在 0x24 不前移
#   [边界4] fence 按 nop 顺序执行，PC 正常 +4 推进
#
# 地址    机器码      汇编                       这一步在干什么
# 0x00    01100093    addi  x1, x0, 17           x1 = 17（奇数，供 jalr 目标清零测试）
# 0x04    00408167    jalr  x2, x1, 4            目标=(17+4)&~1=20=0x14；x2=PC+4=0x08
# 0x08    0aa00193    addi  x3, x0, 0xaa         被跳过（jalr 已跳走），x3 应保持 0
# 0x0c    0bb00193    addi  x3, x0, 0xbb         被跳过
# 0x10    0cc00193    addi  x3, x0, 0xcc         被跳过
# 0x14    00500213    addi  x4, x0, 5            jalr 落点（21 清零为 20），x4 = 5
# 0x18    0000100f    fence.i                    nop，顺序执行，halt=0，PC -> 0x1c
# 0x1c    02400067    jalr  x0, x0, 0x24         跳 0x24；rd=x0 不写回（x0 恒 0）
# 0x20    0dd00293    addi  x5, x0, 0xdd         被跳过（jalr x0 已跳走），x5 应保持 0
# 0x24    00100073    ebreak                     halt=1，PC 冻结在 0x24
# 0x28    0ee00313    addi  x6, x0, 0xee         不应执行（halt 后冻结），x6 应保持 0
