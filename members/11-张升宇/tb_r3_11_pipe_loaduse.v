//==========================================================
// 文件名  : tb_r3_11_pipe_loaduse.v
// 作者    : 11 张升宇（第三轮 · Load-Use 1 拍停顿 + 气泡专项验证）
// 功能    : 直接例化 cpu_pipe_top，自检任务书三组必测场景：
//           ① lw 后紧跟 add：rs1 冲突 / rs2 冲突各一次；
//           ② lb/lh/lbu/lhu 后紧跟运算与 beq 分支；
//           ③ lw x0, 0(x0) 后紧跟 add（rd=x0 不应停顿）。
//           另测"停顿+跳转冲刷同拍"优先级（lw 后紧跟 taken beq），
//           统计 stall_flag 次数，dump VCD 供波形出图。
// 约定    : 纯 Verilog-2001；程序 tb 内编码写 u_imem.mem，无外部 hex。
// 运行    : iverilog -g2001 -Wall -o out.vvp rtl/pc.v rtl/imem.v rtl/decoder.v
//             rtl/imm_gen.v rtl/regfile.v rtl/alu.v rtl/branch_unit.v
//             rtl/dmem.v rtl/mul_unit.v pipeline/rtl/*.v
//             members/11-张升宇/tb_r3_11_pipe_loaduse.v && vvp out.vvp
//==========================================================
`timescale 1ns / 1ps

module tb_r3_11_pipe_loaduse;
    reg         clk, rst_n;
    wire [31:0] pc, instr, alu_y, mem_addr, mem_wdata, mem_rdata;
    wire        mem_we, halted, stall_flag, flush_flag;
    wire [31:0] halt_pc;
    integer     errors, idx;
    integer     stall_cycles;      // stall_flag 高的拍数（每拍下降沿采样）
    integer     flush_cycles;
    integer     cycle_no;

    cpu_pipe_top u_cpu (
        .clk        (clk),
        .rst_n      (rst_n),
        .pc         (pc),
        .instr      (instr),
        .alu_y      (alu_y),
        .mem_we     (mem_we),
        .mem_addr   (mem_addr),
        .mem_wdata  (mem_wdata),
        .mem_rdata  (mem_rdata),
        .halted     (halted),
        .halt_pc    (halt_pc),
        .stall_flag (stall_flag),
        .flush_flag (flush_flag)
    );

    initial clk = 1'b0;
    always #5 clk = ~clk;

    // ---- 编码函数（与公共 tb 同法） ----
    function [31:0] enc_r;
        input [6:0] f7; input [4:0] rs2, rs1; input [2:0] f3; input [4:0] rd;
        enc_r = {f7, rs2, rs1, f3, rd, 7'b0110011};
    endfunction
    function [31:0] enc_i;
        input [11:0] imm; input [4:0] rs1; input [2:0] f3; input [4:0] rd; input [6:0] op;
        enc_i = {imm, rs1, f3, rd, op};
    endfunction
    function [31:0] enc_s;
        input [11:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_s = {imm[11:5], rs2, rs1, f3, imm[4:0], 7'b0100011};
    endfunction
    function [31:0] enc_b;
        input [12:0] imm; input [4:0] rs2, rs1; input [2:0] f3;
        enc_b = {imm[12], imm[10:5], rs2, rs1, f3, imm[4:1], imm[11], 7'b1100011};
    endfunction

    // ---- 逐拍事件记录：停顿拍打印 PC 冻结与气泡插入证据 ----
    always @(negedge clk) begin
        if (rst_n && !halted) begin
            cycle_no = cycle_no + 1;
            if (stall_flag) begin
                stall_cycles = stall_cycles + 1;
                $display("[STALL #%0d] cyc=%0d t=%0t if_pc=0x%02h id_pc=0x%02h ex_pc=0x%02h ex_rd=x%0d ex_is_load=%b id_instr=0x%08h",
                         stall_cycles, cycle_no, $time, pc, u_cpu.id_pc, u_cpu.ex_pc,
                         u_cpu.ex_rd, u_cpu.ex_is_load, u_cpu.id_instr);
            end
            if (flush_flag) begin
                flush_cycles = flush_cycles + 1;
                $display("[FLUSH #%0d] cyc=%0d t=%0t ex_pc=0x%02h target=0x%02h",
                         flush_cycles, cycle_no, $time, u_cpu.ex_pc, u_cpu.ex_jump_target);
            end
        end
    end

    // ---- 气泡检查：停顿次拍 ID/EX 必须被 flush 成气泡（控制全零） ----
    reg prev_stall;
    always @(posedge clk) begin
        if (rst_n) prev_stall <= stall_flag;
    end
    always @(negedge clk) begin
        if (rst_n && prev_stall && !flush_flag) begin
            if (u_cpu.ex_reg_we !== 1'b0 || u_cpu.ex_mem_we !== 1'b0) begin
                $display("FAIL [bubble]: 停顿次拍 ID/EX 未插气泡 ex_reg_we=%b ex_mem_we=%b t=%0t",
                         u_cpu.ex_reg_we, u_cpu.ex_mem_we, $time);
                errors = errors + 1;
            end
        end
    end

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

    initial begin
        $dumpfile("tb_r3_11_pipe_loaduse.vcd");
        $dumpvars(0, tb_r3_11_pipe_loaduse);

        errors = 0; idx = 0; stall_cycles = 0; flush_cycles = 0;
        cycle_no = 0; prev_stall = 1'b0;

        // ================= 场景① lw 后紧跟 add =================
        // 0x00: addi x1, x0, 100          （基址/数据铺垫）
        u_cpu.u_imem.mem[idx] = enc_i(12'd100, 5'd0, 3'b000, 5'd1, 7'b0010011); idx=idx+1;
        // 0x04: addi x2, x0, 7
        u_cpu.u_imem.mem[idx] = enc_i(12'd7, 5'd0, 3'b000, 5'd2, 7'b0010011); idx=idx+1;
        // 0x08: sw x1, 0(x0)              mem[0]=100
        u_cpu.u_imem.mem[idx] = enc_s(12'd0, 5'd1, 5'd0, 3'b010); idx=idx+1;
        // 0x0C: lw x3, 0(x0)              x3<-100
        u_cpu.u_imem.mem[idx] = enc_i(12'd0, 5'd0, 3'b010, 5'd3, 7'b0000011); idx=idx+1;
        // 0x10: add x4, x3, x2            rs1 冲突：Load-Use 停顿 1 拍 + MEM/WB 前递 -> 107
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd2, 5'd3, 3'b000, 5'd4); idx=idx+1;
        // 0x14: lw x5, 0(x0)              x5<-100
        u_cpu.u_imem.mem[idx] = enc_i(12'd0, 5'd0, 3'b010, 5'd5, 7'b0000011); idx=idx+1;
        // 0x18: add x6, x2, x5            rs2 冲突：Load-Use 停顿 1 拍 -> 107
        u_cpu.u_imem.mem[idx] = enc_r(7'b0000000, 5'd5, 5'd2, 3'b000, 5'd6); idx=idx+1;

        // ================= 场景② lb/lh/lbu/lhu + 运算 + beq =================
        // 0x1C: addi x7, x0, -1           x7=0xFFFFFFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'hFFF, 5'd0, 3'b000, 5'd7, 7'b0010011); idx=idx+1;
        // 0x20: sw x7, 4(x0)              mem[1]=0xFFFFFFFF（字节/半字全 1）
        u_cpu.u_imem.mem[idx] = enc_s(12'd4, 5'd7, 5'd0, 3'b010); idx=idx+1;
        // 0x24: lb x8, 4(x0)              x8<-0xFFFFFFFF（符号扩展）
        u_cpu.u_imem.mem[idx] = enc_i(12'd4, 5'd0, 3'b000, 5'd8, 7'b0000011); idx=idx+1;
        // 0x28: addi x9, x8, 1            Load-Use rs1 停顿 -> x9=0
        u_cpu.u_imem.mem[idx] = enc_i(12'd1, 5'd8, 3'b000, 5'd9, 7'b0010011); idx=idx+1;
        // 0x2C: lbu x10, 4(x0)            x10<-0xFF
        u_cpu.u_imem.mem[idx] = enc_i(12'd4, 5'd0, 3'b100, 5'd10, 7'b0000011); idx=idx+1;
        // 0x30: addi x11, x10, 1          Load-Use rs1 停顿 -> x11=0x100
        u_cpu.u_imem.mem[idx] = enc_i(12'd1, 5'd10, 3'b000, 5'd11, 7'b0010011); idx=idx+1;
        // 0x34: lh x12, 4(x0)             x12<-0xFFFFFFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'd4, 5'd0, 3'b001, 5'd12, 7'b0000011); idx=idx+1;
        // 0x38: beq x12, x7, +8           Load-Use rs1 停顿 + taken（跳 0x40）
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd7, 5'd12, 3'b000); idx=idx+1;
        // 0x3C: addi x13, x0, 99          投机指令，必须被冲刷（x13 保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'd99, 5'd0, 3'b000, 5'd13, 7'b0010011); idx=idx+1;
        // 0x40: lhu x14, 4(x0)            x14<-0xFFFF
        u_cpu.u_imem.mem[idx] = enc_i(12'd4, 5'd0, 3'b101, 5'd14, 7'b0000011); idx=idx+1;
        // 0x44: beq x14, x14, +8          Load-Use rs1/rs2 停顿 + taken（跳 0x4C）
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd14, 5'd14, 3'b000); idx=idx+1;
        // 0x48: addi x15, x0, 88          投机指令，必须被冲刷（x15 保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'd88, 5'd0, 3'b000, 5'd15, 7'b0010011); idx=idx+1;

        // ================= 场景③ rd=x0 不应停顿 =================
        // 0x4C: lw x0, 0(x0)              目标 x0：hazard_unit 不应停顿
        u_cpu.u_imem.mem[idx] = enc_i(12'd0, 5'd0, 3'b010, 5'd0, 7'b0000011); idx=idx+1;
        // 0x50: addi x16, x0, 5           读 x0：不得因上一条 lw 停顿 -> x16=5
        u_cpu.u_imem.mem[idx] = enc_i(12'd5, 5'd0, 3'b000, 5'd16, 7'b0010011); idx=idx+1;

        // ================= 附加：停顿与跳转冲刷同拍（优先级） =================
        // 0x54: lw x17, 0(x0)             x17<-100
        u_cpu.u_imem.mem[idx] = enc_i(12'd0, 5'd0, 3'b010, 5'd17, 7'b0000011); idx=idx+1;
        // 0x58: beq x17, x1, +8           Load-Use 停顿 1 拍后 taken（跳 0x60）；
        //                                 契约：redirect/halt 冲刷优先于 Load-Use 停顿
        u_cpu.u_imem.mem[idx] = enc_b(13'd8, 5'd1, 5'd17, 3'b000); idx=idx+1;
        // 0x5C: addi x18, x0, 77          投机指令，必须被冲刷（x18 保持 0）
        u_cpu.u_imem.mem[idx] = enc_i(12'd77, 5'd0, 3'b000, 5'd18, 7'b0010011); idx=idx+1;
        // 0x60: addi x19, x0, 42          跳转目标 -> x19=42
        u_cpu.u_imem.mem[idx] = enc_i(12'd42, 5'd0, 3'b000, 5'd19, 7'b0010011); idx=idx+1;
        // 0x64: ebreak                    停机（EX 级生效）
        u_cpu.u_imem.mem[idx] = 32'h0010_0073; idx=idx+1;

        $display("已装载 %0d 条指令（Load-Use 停顿专项：rs1/rs2 冲突、4 种 load+beq、x0 不停顿、冲刷优先级）", idx);

        rst_n = 1'b0;
        #22;
        rst_n = 1'b1;

        // 等待停机（ebreak 走完 WB），上限 80 拍防死循环
        begin : wait_halt
            integer k;
            for (k = 0; k < 80; k = k + 1) begin
                @(posedge clk);
                if (halted) disable wait_halt;
            end
        end
        #1;

        if (!halted) begin
            $display("FAIL [halt]: 80 拍内未停机");
            errors = errors + 1;
        end else begin
            $display("PASS [halt]: halted=1 halt_pc=0x%02h", halt_pc);
        end

        // ---- 结果检查 ----
        chk_reg(5'd4,  32'd107,        "lw_add_rs1");        // 场景① rs1
        chk_reg(5'd6,  32'd107,        "lw_add_rs2");        // 场景① rs2
        chk_reg(5'd9,  32'd0,          "lb_addi");           // 场景② lb(-1)+1=0
        chk_reg(5'd11, 32'h0000_0100,  "lbu_addi");          // 场景② lbu(0xFF)+1
        chk_reg(5'd12, 32'hFFFF_FFFF,  "lh_beq_taken");      // 场景② lh 符号扩展 + beq 命中
        chk_reg(5'd13, 32'd0,          "flush_spec_1");      // 投机 addi 被冲刷
        chk_reg(5'd14, 32'h0000_FFFF,  "lhu_beq_taken");     // 场景② lhu 零扩展 + beq 命中
        chk_reg(5'd15, 32'd0,          "flush_spec_2");      // 投机 addi 被冲刷
        chk_reg(5'd16, 32'd5,          "x0_no_stall");       // 场景③
        chk_reg(5'd18, 32'd0,          "flush_spec_3");      // 附加：投机被冲刷
        chk_reg(5'd19, 32'd42,         "redirect_target");   // 附加：跳转目标执行

        // ---- stall_flag 次数统计（期望 8 次 Load-Use 停顿）----
        // ①rs1 + ①rs2 + lb+addi + lbu+addi + lh+beq + lhu+beq + lw/beq(附加) = 7 次
        // （场景③ lw x0 后 addi 读 x0：0 次）
        if (stall_cycles !== 7) begin
            $display("FAIL [stall_count]: stall_flag 共 %0d 拍，期望 7", stall_cycles);
            errors = errors + 1;
        end else begin
            $display("PASS [stall_count]: stall_flag 共 %0d 拍（每次恰 1 拍）", stall_cycles);
        end
        if (flush_cycles !== 3) begin
            $display("FAIL [flush_count]: flush_flag 共 %0d 拍，期望 3（3 条 taken beq）", flush_cycles);
            errors = errors + 1;
        end else begin
            $display("PASS [flush_count]: flush_flag 共 %0d 拍", flush_cycles);
        end
        $display("总执行 %0d 拍（含停顿与冲刷惩罚）", cycle_no);

        if (errors == 0)
            $display("=== tb_r3_11_pipe_loaduse PASS: 0 error ===");
        else
            $display("=== tb_r3_11_pipe_loaduse FAIL: %0d error ===", errors);
        $finish;
    end
endmodule