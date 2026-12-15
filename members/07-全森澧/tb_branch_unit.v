//==========================================================
// 文件名  : tb_branch_unit.v
// 模块名  : tb_branch_unit
// 功能    : branch_unit 单元测试。分五层：
//           L1 指令语义（期望值硬编码）
//           L2 逐位穷举 32 个位 × 5 种情形
//           L3 四态组合矩阵（8 × 8 操作数）
//           L4 编码边界（00 不跳 / 11 非法 / branch_op 含 X、Z）
//           L5 未知之后能否恢复
// 作者    : 全森澧（07）
// 日期    : 2026-12-14
// 说明    : 1) 比对一律用 !==（四态），x / z 也判失败，不会静默放过。
//           2) 操作数含 X/Z 时期望值就是 1'bx：本模块刻意把 X 传播到 taken。
//           3) $display 一律 ASCII，中文只放注释（Windows 控制台按 GBK 解码会乱码）。
//==========================================================
`timescale 1ns / 1ps

module tb_branch_unit;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [1:0]  branch_op;
    wire        taken;

    integer err_cnt;
    integer case_cnt;
    integer c0;
    integer e0;
    integer bit_i;
    integer i;
    integer j;

    // 逐位穷举的基值：0/1 交错，任何一位被漏比较都会暴露
    reg [31:0] base;
    // 取值表
    reg [31:0] v [0:7];

    branch_unit u_dut (
        .a         (a),
        .b         (b),
        .branch_op (branch_op),
        .taken     (taken)
    );

    //==================================================
    // L3 用的独立判据：32 位相等关系的三值结果
    //   返回 1'b1 = 确定相等，1'b0 = 确定不等，1'bx = 不确定
    //
    //   规则（IEEE 1364 相等运算符语义）：
    //     只要存在某一位"两边都是已知值且不同"，相等关系就确定为假，
    //     其余未知位不再产生歧义，结果是 0；
    //     只有在"已知位全部相同、且至少一位未知"时结果才是 x。
    //
    //   这段是按位循环逐位判断，与被测模块"整字向量 == "是两种做法，
    //   所以拿它当 L3 的期望值来源不算循环论证。
    //==================================================
    function eq3;
        input [31:0] xa;
        input [31:0] xb;
        integer k;
        reg     amb;
        begin
            amb = 1'b0;
            eq3 = 1'b1;
            for (k = 0; k < 32; k = k + 1) begin
                if (((xa[k] === 1'b0) && (xb[k] === 1'b1)) ||
                    ((xa[k] === 1'b1) && (xb[k] === 1'b0))) begin
                    eq3 = 1'b0;          // 确定不等，压过一切未知位
                    amb = 1'b0;
                end else if (((xa[k] !== 1'b0) && (xa[k] !== 1'b1)) ||
                             ((xb[k] !== 1'b0) && (xb[k] !== 1'b1))) begin
                    amb = 1'b1;          // 该位有未知，先记下
                end
            end
            if ((eq3 === 1'b1) && amb)
                eq3 = 1'bx;
        end
    endfunction

    // 单条断言。不逐条打印 PASS，只在失败时输出明细，避免刷屏
    task check;
        input exp;
        begin
            #1;
            case_cnt = case_cnt + 1;
            if (taken !== exp) begin
                err_cnt = err_cnt + 1;
                $display("FAIL: op=%b a=%h b=%h  taken=%b  exp=%b",
                         branch_op, a, b, taken, exp);
            end
        end
    endtask

    task layer_begin;
        begin
            c0 = case_cnt;
            e0 = err_cnt;
        end
    endtask

    initial begin
        err_cnt  = 0;
        case_cnt = 0;
        base     = 32'h5A5A_5A5A;

        //--------------------------------------------------
        // L1 指令语义：beq / bne 对相等与不等的判定
        //   期望值按 docs/interface.md §3.5 直接写死，
        //   这一层不依赖任何判据函数。
        //--------------------------------------------------
        $display("---- L1 instruction semantics ----");
        layer_begin;

        v[0] = 32'h0000_0000;
        v[1] = 32'h0000_0001;
        v[2] = 32'h0000_0005;
        v[3] = 32'hFFFF_FFFF;
        v[4] = 32'h8000_0000;
        v[5] = 32'hDEAD_BEEF;
        v[6] = 32'h7FFF_FFFF;
        v[7] = 32'hFFFF_FFFE;

        for (i = 0; i < 8; i = i + 1) begin
            a = v[i];
            b = v[i];
            branch_op = 2'b01; check(1'b1);   // beq 相等 -> 跳
            branch_op = 2'b10; check(1'b0);   // bne 相等 -> 不跳
        end

        // 已知的不等对：只差一位 / 只差最高位 / 只差最低位
        a = 32'h0000_0000; b = 32'h8000_0000;
        branch_op = 2'b01; check(1'b0);
        branch_op = 2'b10; check(1'b1);

        a = 32'hDEAD_BEEF; b = 32'hDEAD_BEEE;
        branch_op = 2'b01; check(1'b0);
        branch_op = 2'b10; check(1'b1);

        a = 32'h7FFF_FFFF; b = 32'hFFFF_FFFF;
        branch_op = 2'b01; check(1'b0);
        branch_op = 2'b10; check(1'b1);

        $display("  L1 instruction semantics  : %0d vectors, %0d error",
                 case_cnt - c0, err_cnt - e0);

        //--------------------------------------------------
        // L2 逐位穷举：32 个位 × 5 种情形
        //   目的是抓"某一位没被比较"这类错误：若实现把 32 位写成
        //   16 位、或位选写错，对应的 bit_i 一定会 FAIL。
        //--------------------------------------------------
        $display("---- L2 per-bit exhaustive, 32 bits x 5 cases ----");
        layer_begin;

        for (bit_i = 0; bit_i < 32; bit_i = bit_i + 1) begin

            // (1) 只有这一位是 1，两边相同 -> 相等
            a = (32'd1 << bit_i);
            b = (32'd1 << bit_i);
            branch_op = 2'b01; check(1'b1);
            branch_op = 2'b10; check(1'b0);

            // (2) 只有这一位是 1，另一边全 0 -> 不等
            a = (32'd1 << bit_i);
            b = 32'd0;
            branch_op = 2'b01; check(1'b0);
            branch_op = 2'b10; check(1'b1);

            // (3) 在 0/1 交错的基值上只翻这一位 -> 不等
            a = base;
            b = base ^ (32'd1 << bit_i);
            branch_op = 2'b01; check(1'b0);
            branch_op = 2'b10; check(1'b1);

            // (4) 这一位置成 X，其余位两边相同 -> 未知
            a = base;
            a[bit_i] = 1'bx;
            b = base;
            branch_op = 2'b01; check(1'bx);
            branch_op = 2'b10; check(1'bx);

            // (5) 这一位置成 Z，其余位两边相同 -> 未知
            a = base;
            b = base;
            b[bit_i] = 1'bz;
            branch_op = 2'b01; check(1'bx);
            branch_op = 2'b10; check(1'bx);
        end

        $display("  L2 per-bit exhaustive     : %0d vectors, %0d error",
                 case_cnt - c0, err_cnt - e0);

        //--------------------------------------------------
        // L3 四态组合矩阵：8 种操作数 × 8 种操作数
        //   把 all-0 / all-1 / all-X / all-Z / 部分X / 部分Z /
        //   只差最高位 / 只差最低位 放在一张表里两两组合，
        //   覆盖 X 与 Z 的交叉以及"含未知位"的全部位置组合。
        //   期望值来自逐位推导的 eq3()，不是抄仿真结果。
        //--------------------------------------------------
        $display("---- L3 four-state matrix, 8 x 8 operands ----");
        layer_begin;

        v[0] = 32'h0000_0000;
        v[1] = 32'hFFFF_FFFF;
        v[2] = 32'hxxxx_xxxx;
        v[3] = 32'hzzzz_zzzz;
        v[4] = 32'h0000_00x0;
        v[5] = 32'h0000_00z0;
        v[6] = 32'h8000_0000;
        v[7] = 32'hFFFF_FFFE;

        for (i = 0; i < 8; i = i + 1) begin
            for (j = 0; j < 8; j = j + 1) begin
                a = v[i];
                b = v[j];

                // 期望值来自逐位推导的 eq3()，不是抄仿真结果
                branch_op = 2'b01; check( eq3(a, b));
                branch_op = 2'b10; check(~eq3(a, b));
            end
        end

        // 关键语义点：确定的不匹配要压过未知位。
        //   这一组是为了把"含 X 就一定输出 X"这个常见误解钉死。
        $display("---- L3b definite mismatch overrides unknown ----");

        // (a) 最高位已知且不同 -> 确定不等，哪怕低位有 X
        a = 32'hFFFF_FFFF; b = 32'h0000_00x0;
        branch_op = 2'b01; check(1'b0);
        branch_op = 2'b10; check(1'b1);

        // (b) 已知位全部相同、只有一位是 X -> 不确定
        a = 32'h0000_0000; b = 32'h0000_00x0;
        branch_op = 2'b01; check(1'bx);
        branch_op = 2'b10; check(1'bx);

        // (c) 同上，把 X 换成 Z -> 仍是不确定
        a = 32'h0000_0000; b = 32'h0000_00z0;
        branch_op = 2'b01; check(1'bx);
        branch_op = 2'b10; check(1'bx);

        // (d) 高 28 位相同，低 4 位有 z -> 不确定
        a = 32'hDEAD_BEEF; b = 32'hDEAD_BEEz;
        branch_op = 2'b01; check(1'bx);
        branch_op = 2'b10; check(1'bx);

        // (e) 低 4 位确定不同 -> 不等，与上一条只差"低 4 位是否已知"
        a = 32'hDEAD_BEEF; b = 32'hDEAD_BEE0;
        branch_op = 2'b01; check(1'b0);
        branch_op = 2'b10; check(1'b1);

        $display("  L3 four-state matrix      : %0d vectors, %0d error",
                 case_cnt - c0, err_cnt - e0);

        //--------------------------------------------------
        // L4 编码边界：00 不跳、11 非法、branch_op 自身含 X/Z
        //   关键点：这几种情况下 taken 必须是确定的 0，
        //   即使操作数全 X 也不能被污染成 X。
        //--------------------------------------------------
        $display("---- L4 opcode boundary ----");
        layer_begin;

        for (i = 0; i < 8; i = i + 1) begin
            a = v[i];
            b = v[i];
            branch_op = 2'b00; check(1'b0);
            branch_op = 2'b11; check(1'b0);

            b = v[(i + 1) % 8];
            branch_op = 2'b00; check(1'b0);
            branch_op = 2'b11; check(1'b0);
        end

        // branch_op 自身含 X / Z -> 落 default，必须给确定的 0
        a = 32'h0000_0005; b = 32'h0000_0005;
        branch_op = 2'b1x; check(1'b0);
        branch_op = 2'b0x; check(1'b0);
        branch_op = 2'bx1; check(1'b0);
        branch_op = 2'bx0; check(1'b0);
        branch_op = 2'bxx; check(1'b0);
        branch_op = 2'bzz; check(1'b0);
        branch_op = 2'bzx; check(1'b0);

        a = 32'hxxxx_xxxx; b = 32'hzzzz_zzzz;   // 操作数也不确定，仍须为 0
        branch_op = 2'b1x; check(1'b0);
        branch_op = 2'bxx; check(1'b0);
        branch_op = 2'b00; check(1'b0);
        branch_op = 2'b11; check(1'b0);

        $display("  L4 opcode boundary        : %0d vectors, %0d error",
                 case_cnt - c0, err_cnt - e0);

        //--------------------------------------------------
        // L5 未知之后能否恢复：确认没有锁存、没有残留
        //--------------------------------------------------
        $display("---- L5 recovery after unknown ----");
        layer_begin;

        a = 32'd5; b = 32'd5;           branch_op = 2'b01; check(1'b1);
        a = 32'hxxxx_xxxx; b = 32'd0;   branch_op = 2'b01; check(1'bx);
        a = 32'd5; b = 32'd5;           branch_op = 2'b01; check(1'b1);
        a = 32'hzzzz_zzzz; b = 32'd0;   branch_op = 2'b01; check(1'bx);
        a = 32'd7; b = 32'd8;           branch_op = 2'b10; check(1'b1);
        a = 32'd7; b = 32'd7;           branch_op = 2'b10; check(1'b0);
        a = 32'hxxxx_xxxx; b = 32'hzzzz_zzzz; branch_op = 2'b00; check(1'b0);
        a = 32'd7; b = 32'd8;           branch_op = 2'b10; check(1'b1);

        $display("  L5 recovery after unknown : %0d vectors, %0d error",
                 case_cnt - c0, err_cnt - e0);

        //--------------------------------------------------
        // 汇总
        //--------------------------------------------------
        $display("total vectors: %0d", case_cnt);

        if (err_cnt == 0)
            $display("=== tb_branch_unit PASS: 0 error ===");
        else
            $display("=== tb_branch_unit FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
