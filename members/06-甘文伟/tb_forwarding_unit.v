//==========================================================
// 文件名  : tb_forwarding_unit.v
// 模块名  : tb_forwarding_unit
// 功能    : forwarding_unit 单元测试（EX/MEM 与 MEM/WB 前递、
//           双命中优先级、x0 保护、Load 禁止 EX/MEM 前递等边界）
// 作者    : 06 甘文伟
// 日期    : 2026-12-26
// 接口版本: pipeline_interface.md v1.0 (§1.5)
//==========================================================
`timescale 1ns / 1ps

module tb_forwarding_unit;

    reg  [4:0] ex_rs1;
    reg  [4:0] ex_rs2;
    reg        mem_reg_we;
    reg  [1:0] mem_wb_sel;
    reg  [4:0] mem_rd;
    reg        wb_reg_we;
    reg  [4:0] wb_rd;
    wire [1:0] fwd_a;
    wire [1:0] fwd_b;

    integer errors;
    integer case_id;

    forwarding_unit u_dut (
        .ex_rs1     (ex_rs1),
        .ex_rs2     (ex_rs2),
        .mem_reg_we (mem_reg_we),
        .mem_wb_sel (mem_wb_sel),
        .mem_rd     (mem_rd),
        .wb_reg_we  (wb_reg_we),
        .wb_rd      (wb_rd),
        .fwd_a      (fwd_a),
        .fwd_b      (fwd_b)
    );

    // 统一激励与比对任务：使用 !== 捕获 x/z，每用例保持 10ns 便于波形观察
    task run_case;
        input [255:0] tag;
        input [4:0]   in_rs1;
        input [4:0]   in_rs2;
        input         in_mem_we;
        input [1:0]   in_mem_wb_sel;
        input [4:0]   in_mem_rd;
        input         in_wb_we;
        input [4:0]   in_wb_rd;
        input [1:0]   exp_a;
        input [1:0]   exp_b;
        begin
            case_id    = case_id + 1;
            ex_rs1     = in_rs1;
            ex_rs2     = in_rs2;
            mem_reg_we = in_mem_we;
            mem_wb_sel = in_mem_wb_sel;
            mem_rd     = in_mem_rd;
            wb_reg_we  = in_wb_we;
            wb_rd      = in_wb_rd;
            #5;
            if ((fwd_a !== exp_a) || (fwd_b !== exp_b)) begin
                errors = errors + 1;
                $display("FAIL [#%02d %0s]: rs1=%0d rs2=%0d mem(we=%b,sel=%b,rd=%0d) wb(we=%b,rd=%0d) -> got=(%b,%b) exp=(%b,%b)",
                         case_id, tag, ex_rs1, ex_rs2, mem_reg_we, mem_wb_sel, mem_rd,
                         wb_reg_we, wb_rd, fwd_a, fwd_b, exp_a, exp_b);
            end else begin
                $display("PASS [#%02d %0s]: fwd_a=%b fwd_b=%b", case_id, tag, fwd_a, fwd_b);
            end
            #5;
        end
    endtask

    initial begin
        errors  = 0;
        case_id = 0;

        // 1. 无写使能：即使 rd 相同也不前递
        run_case("no_we_same_rd",
                 5'd1, 5'd2, 1'b0, 2'b00, 5'd1, 1'b0, 5'd2,
                 2'b00, 2'b00);

        // 2. 有写使能但寄存器号不匹配
        run_case("we_no_match",
                 5'd1, 5'd2, 1'b1, 2'b00, 5'd3, 1'b1, 5'd4,
                 2'b00, 2'b00);

        // 3. EX/MEM -> EX 命中 rs1（ALU, wb_sel=00）
        run_case("ex_mem_rs1_alu",
                 5'd5, 5'd6, 1'b1, 2'b00, 5'd5, 1'b0, 5'd0,
                 2'b10, 2'b00);

        // 4. EX/MEM -> EX 命中 rs2（PC+4, wb_sel=10，jal/jalr 返回地址前递）
        run_case("ex_mem_rs2_pc4",
                 5'd5, 5'd1, 1'b1, 2'b10, 5'd1, 1'b0, 5'd0,
                 2'b00, 2'b10);

        // 5. EX/MEM -> EX 同时命中 rs1/rs2（MUL, wb_sel=11）
        run_case("ex_mem_both_mul",
                 5'd13, 5'd13, 1'b1, 2'b11, 5'd13, 1'b0, 5'd0,
                 2'b10, 2'b10);

        // 6. MEM/WB -> EX 命中 rs1
        run_case("mem_wb_rs1",
                 5'd8, 5'd9, 1'b0, 2'b00, 5'd0, 1'b1, 5'd8,
                 2'b01, 2'b00);

        // 7. MEM/WB -> EX 命中 rs2
        run_case("mem_wb_rs2",
                 5'd8, 5'd9, 1'b0, 2'b00, 5'd0, 1'b1, 5'd9,
                 2'b00, 2'b01);

        // 8. MEM/WB -> EX 同时命中 rs1/rs2
        run_case("mem_wb_both",
                 5'd12, 5'd12, 1'b0, 2'b00, 5'd0, 1'b1, 5'd12,
                 2'b01, 2'b01);

        // 9. 交叉命中：EX/MEM 命中 rs1，MEM/WB 命中 rs2
        run_case("cross_memA_wbB",
                 5'd10, 5'd11, 1'b1, 2'b00, 5'd10, 1'b1, 5'd11,
                 2'b10, 2'b01);

        // 10. 交叉命中：MEM/WB 命中 rs1，EX/MEM 命中 rs2
        run_case("cross_wbA_memB",
                 5'd10, 5'd11, 1'b1, 2'b00, 5'd11, 1'b1, 5'd10,
                 2'b01, 2'b10);

        // 11. 双命中优先级（rs1）：EX/MEM 优先于 MEM/WB
        run_case("both_hit_rs1_prio",
                 5'd4, 5'd6, 1'b1, 2'b00, 5'd4, 1'b1, 5'd4,
                 2'b10, 2'b00);

        // 12. 双命中优先级（rs2）：EX/MEM 优先于 MEM/WB
        run_case("both_hit_rs2_prio",
                 5'd6, 5'd4, 1'b1, 2'b00, 5'd4, 1'b1, 5'd4,
                 2'b00, 2'b10);

        // 13. 双命中优先级（rs1 与 rs2 同时双命中）
        run_case("both_hit_ab_prio",
                 5'd4, 5'd4, 1'b1, 2'b00, 5'd4, 1'b1, 5'd4,
                 2'b10, 2'b10);

        // 14. rd == x0 禁止前递（两级同时写 x0）
        run_case("x0_forbid_both",
                 5'd0, 5'd0, 1'b1, 2'b00, 5'd0, 1'b1, 5'd0,
                 2'b00, 2'b00);

        // 15. x0 混合保护：rs1=x0 不前递，rs2=x5 正常走 MEM/WB
        run_case("x0_rs1_forbid_rs2_ok",
                 5'd0, 5'd5, 1'b1, 2'b00, 5'd0, 1'b1, 5'd5,
                 2'b00, 2'b01);

        // 16. Load（mem_wb_sel == 2'b01）禁止从 EX/MEM 前递
        run_case("load_block_ex_mem",
                 5'd10, 5'd10, 1'b1, 2'b01, 5'd10, 1'b0, 5'd0,
                 2'b00, 2'b00);

        // 17. Load 在 MEM 级禁止 EX/MEM，但 MEM/WB 同址有效时回退 MEM/WB
        run_case("load_fallback_wb",
                 5'd10, 5'd10, 1'b1, 2'b01, 5'd10, 1'b1, 5'd10,
                 2'b01, 2'b01);

        // 18. EX/MEM 写使能关闭时，回退命中 MEM/WB
        run_case("mem_we0_fallback_wb",
                 5'd7, 5'd7, 1'b0, 2'b00, 5'd7, 1'b1, 5'd7,
                 2'b01, 2'b01);

        // 19. 高编号寄存器边界 x31 双命中
        run_case("x31_both_hit_prio",
                 5'd31, 5'd31, 1'b1, 2'b00, 5'd31, 1'b1, 5'd31,
                 2'b10, 2'b10);

        if (errors == 0)
            $display("=== tb_forwarding_unit PASS: 0 error ===");
        else
            $display("=== tb_forwarding_unit FAIL: %0d error ===", errors);

        $finish;
    end

endmodule
