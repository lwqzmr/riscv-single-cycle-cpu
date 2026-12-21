//==========================================================
// 文件名  : tb_r2_11_half_mem.v
// 作者    : 11 张升宇（第二轮 · lh / lhu / sh 端到端验证）
// 功能    : 直接例化 cpu_top，自检半字访存两组必测边界：
//           1) sh 写高半字不破坏低半字 / 写低半字不破坏高半字；
//           2) lh 读 0x8001 符号扩展 0xFFFF8001，lhu 零扩展 0x00008001。
//           另附正半字符号扩展、同址覆盖 + sw 后紧跟 lh 写后读用例。
// 约定    : 纯 Verilog-2001；程序用 enc_i/enc_s/enc_u 在 tb 内编码，
//           直接写入 u_cpu.u_imem.mem，与公共 tb 同法，无外部 hex 依赖。
// 运行    : iverilog -g2001 -o out.vvp rtl/*.v members/11-张升宇/tb_r2_11_half_mem.v
//           vvp out.vvp   （仓库根目录）
//==========================================================
`timescale 1ns / 1ps

module tb_r2_11_half_mem;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we;
    integer     errors, idx;

    cpu_top u_cpu (
        .clk       (clk),
        .rst_n     (rst_n),
        .pc        (pc),
        .instr     (instr),
        .alu_y     (alu_y),
        .mem_we    (mem_we),
        .mem_addr  (mem_addr),
        .mem_wdata (mem_wdata),
        .mem_rdata (mem_rdata)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---- 控制信号逐拍自检：每个下降沿（组合逻辑已稳定）核对 lh/lhu/sh 拍 ----
    // 期望值来源：rtl/decoder.v Load/Store 分支 + docs/interface.md §3
    always @(negedge clk) begin
        if (rst_n) begin
            case (pc)
                32'h14: begin  // sh x2, 0(x0)：写低半字
                    chk_sig("sh_low_sig",
                        {u_cpu.mem_we, u_cpu.reg_we, u_cpu.wb_sel, u_cpu.imm_sel,
                         u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                         u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op},
                        {1'b1, 1'b0, 2'b00, 3'b001,
                         4'b0000, 2'b00, 1'b1,
                         3'b000, 2'b00, 3'b001});
                    if (mem_addr !== 32'h0 || mem_wdata !== 32'h0000_ABCD) begin
                        $display("FAIL [sh_low_bus]: addr=0x%08h wdata=0x%08h", mem_addr, mem_wdata);
                        errors = errors + 1;
                    end
                end
                32'h24: begin  // sh x4, 2(x0)：写高半字
                    chk_sig("sh_high_sig",
                        {u_cpu.mem_we, u_cpu.reg_we, u_cpu.wb_sel, u_cpu.imm_sel,
                         u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                         u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op},
                        {1'b1, 1'b0, 2'b00, 3'b001,
                         4'b0000, 2'b00, 1'b1,
                         3'b000, 2'b00, 3'b001});
                    if (mem_addr !== 32'h2 || mem_wdata !== 32'h0000_8001) begin
                        $display("FAIL [sh_high_bus]: addr=0x%08h wdata=0x%08h", mem_addr, mem_wdata);
                        errors = errors + 1;
                    end
                end
                32'h2C: begin  // lh x6, 2(x0)：符号扩展读
                    chk_sig("lh_sig",
                        {u_cpu.mem_we, u_cpu.reg_we, u_cpu.wb_sel, u_cpu.imm_sel,
                         u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                         u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op},
                        {1'b0, 1'b1, 2'b01, 3'b000,
                         4'b0000, 2'b00, 1'b1,
                         3'b000, 2'b00, 3'b001});
                    if (mem_addr !== 32'h2 || mem_rdata !== 32'hFFFF_8001) begin
                        $display("FAIL [lh_bus]: addr=0x%08h rdata=0x%08h", mem_addr, mem_rdata);
                        errors = errors + 1;
                    end
                end
                32'h30: begin  // lhu x7, 2(x0)：零扩展读
                    chk_sig("lhu_sig",
                        {u_cpu.mem_we, u_cpu.reg_we, u_cpu.wb_sel, u_cpu.imm_sel,
                         u_cpu.alu_op, u_cpu.alu_a_sel, u_cpu.alu_b_sel,
                         u_cpu.branch_op, u_cpu.jump, u_cpu.mem_op},
                        {1'b0, 1'b1, 2'b01, 3'b000,
                         4'b0000, 2'b00, 1'b1,
                         3'b000, 2'b00, 3'b101});
                    if (mem_addr !== 32'h2 || mem_rdata !== 32'h0000_8001) begin
                        $display("FAIL [lhu_bus]: addr=0x%08h rdata=0x%08h", mem_addr, mem_rdata);
                        errors = errors + 1;
                    end
                end
                default: ;
            endcase
        end
    end

    task chk_sig;
        input [127:0] tag;
        input [20:0]  got;
        input [20:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL [%0s]: sig=0x%06h exp=0x%06h", tag, got, exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: sig=0x%06h", tag, got);
            end
        end
    endtask

    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction

    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction

    function [31:0] enc_u;
        input [19:0] imm20; input [4:0] rd; input [6:0] op;
        enc_u = {imm20, rd, op};
    endfunction

    task chk_reg;
        input [4:0]  r;
        input [31:0] exp;
        input [255:0] tag;
        begin
            if (u_cpu.u_regfile.regs[r] !== exp) begin
                $display("FAIL [%0s]: x%0d=0x%08h exp=0x%08h", tag, r, u_cpu.u_regfile.regs[r], exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: x%0d=0x%08h", tag, r, exp);
            end
        end
    endtask

    task chk_mem;
        input [7:0]   w;
        input [31:0]  exp;
        input [255:0] tag;
        begin
            if (u_cpu.u_dmem.mem[w] !== exp) begin
                $display("FAIL [%0s]: mem[%0d]=0x%08h exp=0x%08h", tag, w, u_cpu.u_dmem.mem[w], exp);
                errors = errors + 1;
            end else begin
                $display("PASS [%0s]: mem[%0d]=0x%08h", tag, w, exp);
            end
        end
    endtask

    initial begin
        errors = 0;
        idx = 0;

        // ---- 构造 x1 = 0x1234_5678（lui + addi） ----
        u_cpu.u_imem.mem[idx] = enc_u(20'h12345, 5'd1, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h678, 5'd1, 3'b000, 5'd1, 7'b0010011); idx = idx + 1;
        // sw x1, 0(x0)          -> mem[0] = 0x1234_5678
        u_cpu.u_imem.mem[idx] = enc_s(12'h000, 5'd1, 5'd0, 3'b010); idx = idx + 1;

        // ---- 构造 x2 = 0x0000_ABCD：lui 0xB 得 0xB000，
        //      imm = 0xABCD - 0xB000 = -0x433（-1075），12 位补码 0xBCD，
        //      addi 符号扩展后 0xB000 - 0x433 = 0xABCD。
        //      注意：低 12 位 0xBCD 本身超有符号范围，不能单条 addi 装载。 ----
        u_cpu.u_imem.mem[idx] = enc_u(20'h0000B, 5'd2, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'hBCD, 5'd2, 3'b000, 5'd2, 7'b0010011); idx = idx + 1;

        // 边界 1a：sh x2, 0(x0) 写低半字（addr[1]=0），高半字 0x1234 须保持
        u_cpu.u_imem.mem[idx] = enc_s(12'h000, 5'd2, 5'd0, 3'b001); idx = idx + 1;
        // lw x3, 0(x0)          -> 0x1234_ABCD
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b010, 5'd3, 7'b0000011); idx = idx + 1;

        // ---- 构造 x4 = 0x0000_8001（lui 0x8 + addi 1） ----
        u_cpu.u_imem.mem[idx] = enc_u(20'h00008, 5'd4, 7'b0110111); idx = idx + 1;
        u_cpu.u_imem.mem[idx] = enc_i(12'h001, 5'd4, 3'b000, 5'd4, 7'b0010011); idx = idx + 1;

        // 边界 1b：sh x4, 2(x0) 写高半字（addr[1]=1），低半字 0xABCD 须保持
        u_cpu.u_imem.mem[idx] = enc_s(12'h002, 5'd4, 5'd0, 3'b001); idx = idx + 1;
        // lw x5, 0(x0)          -> 0x8001_ABCD
        u_cpu.u_imem.mem[idx] = enc_i(12'h000, 5'd0, 3'b010, 5'd5, 7'b0000011); idx = idx + 1;

        // 边界 2：同一地址 0x8001，lh 符号扩展 vs lhu 零扩展
        // lh  x6, 2(x0)         -> 0xFFFF_8001
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b001, 5'd6, 7'b0000011); idx = idx + 1;
        // lhu x7, 2(x0)         -> 0x0000_8001
        u_cpu.u_imem.mem[idx] = enc_i(12'h002, 5'd0, 3'b101, 5'd7, 7'b0000011); idx = idx + 1;
        // 附加：同址覆盖 + 写后读（sh 后紧跟 lh 同地址）
        // sw x1, 4(x0)          -> mem[1] = 0x1234_5678
        u_cpu.u_imem.mem[idx] = enc_s(12'h004, 5'd1, 5'd0, 3'b010); idx = idx + 1;
        // 附加：lh x8, 4(x0) 读正半字 0x5678（bit15=0）-> 0x0000_5678，
        //       验证符号扩展只在 bit15=1 时补 1，正数不扩展（须在 sw 之后读）
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd0, 3'b001, 5'd8, 7'b0000011); idx = idx + 1;
        // sh x4, 6(x0) 覆盖 mem[1] 高半字 -> 0x8001_5678
        u_cpu.u_imem.mem[idx] = enc_s(12'h006, 5'd4, 5'd0, 3'b001); idx = idx + 1;
        // lh x9, 6(x0)（紧跟上一条 sh 的下一拍）-> 0xFFFF_8001
        u_cpu.u_imem.mem[idx] = enc_i(12'h006, 5'd0, 3'b001, 5'd9, 7'b0000011); idx = idx + 1;
        // lw x10, 4(x0)         -> 0x8001_5678（低半字未被覆盖破坏）
        u_cpu.u_imem.mem[idx] = enc_i(12'h004, 5'd0, 3'b010, 5'd10, 7'b0000011); idx = idx + 1;

        // ebreak 停机（v2.0 halt 机制）
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx = idx + 1;

        $display("已装载 %0d 条指令（tb 内编码，lh/lhu/sh 半字访存边界）", idx);

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        repeat (30) @(posedge clk);
        #1;

        // 边界 1a：写低半字不破坏高半字。
        // 中间态由 x3 锁存证明（该拍 lw 读到 0x1234ABCD）；
        // mem[0] 终态已被边界 1b 的高半字写覆盖为 0x8001ABCD，故此处不查 mem[0] 中间值。
        chk_reg(5'd3, 32'h1234_ABCD, "sh_low_keep_high");
        // 边界 1b：写高半字不破坏低半字
        chk_reg(5'd5, 32'h8001_ABCD, "sh_high_keep_low");
        chk_mem(8'd0, 32'h8001_ABCD, "sh_high_mem");
        // 边界 2：符号扩展 vs 零扩展
        chk_reg(5'd6, 32'hFFFF_8001, "lh_sign_ext");
        chk_reg(5'd7, 32'h0000_8001, "lhu_zero_ext");
        // 附加
        chk_reg(5'd8, 32'h0000_5678, "lh_pos_half");
        chk_reg(5'd9, 32'hFFFF_8001, "lh_after_sh_raw");
        chk_reg(5'd10, 32'h8001_5678, "sh_overwrite_keep_low");
        chk_mem(8'd1, 32'h8001_5678, "overwrite_mem");

        if (errors == 0)
            $display("=== tb_r2_11_half_mem PASS: 0 error ===");
        else
            $display("=== tb_r2_11_half_mem FAIL: %0d error ===", errors);
        $finish;
    end
endmodule