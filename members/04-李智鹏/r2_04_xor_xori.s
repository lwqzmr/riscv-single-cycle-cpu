# r2_04_xor_xori.s —— 第二轮 04 李智鹏 的 xor/xori 自检程序清单
# 说明：给人看的对照清单；tb_r2_04_xor_xori.v 用 enc_i/enc_r/enc_u 直接编码写进
#       u_cpu.u_imem.mem，不读本文件（自包含）。机器码由同一编码公式算出并已核。
# 地址   机器码      指令                    期望结果（执行后）
# ----------------------------------------------------------------
0x00   0xFFF00093   addi x1, x0, -1         x1 = 0xFFFF_FFFF
0x04   0xFFF04113   xori x2, x0, -1         x2 = 0xFFFF_FFFF   <- B1: -1 符号扩展
0x08   0x002141B3   xor  x3, x2, x2         x3 = 0x0000_0000   <- B2: x^x=0
0x0C   0xFFF0C213   xori x4, x1, -1         x4 = 0x0000_0000   (取反 0xFFFF_FFFF)
0x10   0xAAAA52B7   lui  x5, 0xAAAA5        x5 = 0xAAAA_5000
0x14   0x55528293   addi x5, x5, 0x555      x5 = 0xAAAA_5555   <- 交替位
0x18   0xFFF2C313   xori x6, x5, -1         x6 = 0x5555_AAAA   <- B3: 交替位取反
0x1C   0x0062C3B3   xor  x7, x5, x6         x7 = 0xFFFF_FFFF
0x20   0x0052C433   xor  x8, x5, x5         x8 = 0x0000_0000
0x24   0x0002C4B3   xor  x9, x5, x0         x9 = 0xAAAA_5555   (x^0=x)
0x28   0x5552C513   xori x10, x5, 0x555     x10= 0xAAAA_5000   (正立即数零扩展)
0x2C   0x000045B3   xor  x11, x0, x0        x11= 0x0000_0000
0x30   0x7FF04613   xori x12, x0, 0x7FF     x12= 0x0000_07FF   <- B5: 最大正立即数
0x34   0x00134693   xori x13, x6, 1         x13= 0x5555_AAAB
0x38   0xFFF2C013   xori x0, x5, -1         x0 仍为 0          <- B6: 写 x0 丢弃
0x3C   0x0062C033   xor  x0, x5, x6         x0 仍为 0          <- B4: 写 x0 丢弃
0x40   0x00C0C733   xor  x14, x1, x12       x14= 0xFFFF_F800
0x44   0x00100073   ebreak                  停机, pc 定格 0x44
0x48   0x06300813   addi x16, x0, 99        不执行, x16=0
