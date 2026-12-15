//==========================================================
// 文件名  : tb_imem.v
// 模块名  : tb_imem
// 功能    : imem 单元测试：自加载、组合读、字节寻址、越界返回nop
// 作者    : 段俊俊
// 预期    : 正常地址读出对应指令，字内偏移结果不变，所有越界地址返回nop
//==========================================================
`timescale 1ns / 1ps
module tb_imem;
    reg  [31:0] addr;
    wire [31:0] instr;
    integer err_cnt;

    localparam NOP = 32'h0000_0013;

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
        #1; // 等imem完成初始化和hex加载

        // 1. 正常地址0x00，第一条指令
        addr = 32'h0000_0000; #1;
        check("addr 0x00", instr, 32'h0050_0093);

        // 2. 正常地址0x04，第二条指令
        addr = 32'h0000_0004; #1;
        check("addr 0x04", instr, 32'h0030_0113);

        // 3. 正常地址0x08，第三条指令
        addr = 32'h0000_0008; #1;
        check("addr 0x08", instr, 32'h0020_81B3);

        // 4. 正常地址0x0C，第四条指令
        addr = 32'h0000_000C; #1;
        check("addr 0x0C", instr, 32'h0030_2023);

        // 5. 合法范围内未加载区，默认nop
        addr = 32'h0000_0010; #1;
        check("合法未加载区 0x10", instr, NOP);

        // 6. 字内偏移地址0x11，和0x10读到同一条指令
        addr = 32'h0000_0011; #1;
        check("字内偏移 0x11", instr, NOP);

        // 7. 第一个越界地址0x100（256字节），返回nop
        addr = 32'h0000_0100; #1;
        check("越界地址 0x100", instr, NOP);

        // 8. 越界地址0x200，返回nop
        addr = 32'h0000_0200; #1;
        check("越界地址 0x200", instr, NOP);

        // 9. 极限越界地址0xFFFFFFFC，返回nop
        addr = 32'hFFFFFFFC; #1;
        check("极限越界地址 0xFFFFFFFC", instr, NOP);

        if (err_cnt == 0)
            $display("=== tb_imem PASS: 0 error ===");
        else
            $display("=== tb_imem FAIL: %0d error ===", err_cnt);

        $finish;
    end
endmodule
