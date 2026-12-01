//==========================================================
// 文件名  : tb_imem.v
// 模块名  : tb_imem
// 功能    : imem 单元测试：程序加载、组合读、addr[7:2] 字节寻址
// 作者    : 员工四（独立全流程）
// 日期    : 2026-12-01
// 预期    : 0x00/0x04/0x08/0x0C/0x10 依次读出 W2 的 5 条指令；
//           0x11 与 0x10 读到同一个字（证明取的是 addr[7:2]）
//==========================================================
`timescale 1ns / 1ps

module tb_imem;

    reg  [31:0] addr;
    wire [31:0] instr;

    integer err_cnt;

    imem u_imem (
        .addr  (addr),
        .instr (instr)
    );

    task check;
        input [127:0] name;
        input [31:0]  got;
        input [31:0]  exp;
        begin
            if (got !== exp) begin
                $display("FAIL: %0s  got=0x%08X  exp=0x%08X", name, got, exp);
                err_cnt = err_cnt + 1;
            end else begin
                $display("PASS: %0s  = 0x%08X", name, got);
            end
        end
    endtask

    initial begin
        err_cnt = 0;
        addr    = 32'd0;

        // 所有 #0 initial 执行完再灌程序，避免和 imem 内部的 NOP 预填抢时序
        #1;
        $readmemh("prog/w2_add_sw.hex", u_imem.mem, 0, 4);
        $display("已加载 prog/w2_add_sw.hex");

        addr = 32'h0000_0000; #1;
        check("addr 0x00", instr, 32'h0050_0093);

        addr = 32'h0000_0004; #1;
        check("addr 0x04", instr, 32'h0030_0113);

        addr = 32'h0000_0008; #1;
        check("addr 0x08", instr, 32'h0020_81B3);

        addr = 32'h0000_000C; #1;
        check("addr 0x0C", instr, 32'h0030_2023);

        addr = 32'h0000_0010; #1;
        check("addr 0x10", instr, 32'h0000_0013);

        // 同一字内的不同字节地址必须读到同一条指令
        addr = 32'h0000_0011; #1;
        check("addr 0x11 与 0x10 同字", instr, 32'h0000_0013);

        // 程序末尾之后是预填的 nop，不是 X
        addr = 32'h0000_0020; #1;
        check("未加载区 = nop", instr, 32'h0000_0013);

        if (err_cnt == 0)
            $display("=== tb_imem PASS: 0 error ===");
        else
            $display("=== tb_imem FAIL: %0d error ===", err_cnt);

        $finish;
    end

endmodule
