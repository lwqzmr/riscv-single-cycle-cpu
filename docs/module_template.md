# 模块文件模板

> 新建 `rtl/xxx.v` 时直接复制下面的骨架，把 `XXX` 换成模块名、把端口换成 `docs/interface.md` 里的真实端口。
> **不要**自己发明端口名。

## 1. 组合逻辑模块模板（如 `alu.v`、`decoder.v`、`imm_gen.v`、`branch_unit.v`）

```verilog
//==========================================================
// 文件名  : alu.v
// 模块名  : alu
// 功能    : 32 位算术逻辑单元，支持加/减/与/或
// 作者    : 你的名字
// 日期    : 2026-12-01
// 接口版本: v1.0（见 docs/interface.md）
//==========================================================
`timescale 1ns / 1ps

module alu (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  alu_op,
    output reg  [31:0] y
);

    // 纯组合逻辑：always @(*) + case，必须有 default，防止推断出锁存器
    always @(*) begin
        case (alu_op)
            3'b000: y = a + b;   // 加
            3'b001: y = a - b;   // 减
            3'b010: y = a & b;   // 与
            3'b011: y = a | b;   // 或
            default: y = 32'd0;  // 必须写，否则 inferred latch
        endcase
    end

endmodule
```

## 2. 时序逻辑模块模板（如 `pc.v`）

```verilog
//==========================================================
// 文件名  : pc.v
// 模块名  : pc
// 功能    : 程序计数器，异步低有效复位
// 作者    : 你的名字
// 日期    : 2026-12-01
// 接口版本: v1.0
//==========================================================
`timescale 1ns / 1ps

module pc (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [31:0] pc_next,
    output reg  [31:0] pc
);

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pc <= 32'd0;      // 复位清零
        else
            pc <= pc_next;    // 每个上升沿装新值
    end

endmodule
```

## 3. 存储器模块模板（如 `imem.v`、`dmem.v`）

```verilog
//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 数据存储器，组合读、时序写
// 作者    : 你的名字
// 日期    : 2026-12-01
// 接口版本: v1.0
//==========================================================
`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output wire [31:0] rdata
);

    reg [31:0] mem [0:63];
    integer i;

    initial begin
        for (i = 0; i < 64; i = i + 1)
            mem[i] = 32'd0;
    end

    // 读：组合，注意 [7:2]
    assign rdata = mem[addr[7:2]];

    // 写：必须判 mem_we，必须等时钟沿
    always @(posedge clk) begin
        if (mem_we)
            mem[addr[7:2]] <= wdata;
    end

endmodule
```

## 4. testbench 模板（`tb/tb_xxx.v`）

```verilog
`timescale 1ns / 1ps

module tb_alu;

    reg  [31:0] a, b;
    reg  [2:0]  alu_op;
    wire [31:0] y;

    alu u_alu (
        .a      (a),
        .b      (b),
        .alu_op (alu_op),
        .y      (y)
    );

    // 检查任务：期望值与实际值不一致就报错
    task check;
        input [31:0] exp;
        begin
            #1;
            if (y !== exp)
                $display("FAIL: alu_op=%b a=%0d b=%0d  expected=%0d actual=%0d",
                         alu_op, a, b, exp, y);
            else
                $display("PASS: alu_op=%b a=%0d b=%0d  y=%0d", alu_op, a, b, y);
        end
    endtask

    initial begin
        // 加
        a = 32'd5;  b = 32'd3;  alu_op = 3'b000; check(32'd8);
        // 减（含借位）
        a = 32'd3;  b = 32'd5;  alu_op = 3'b001; check(32'hFFFF_FFFE);
        // 与
        a = 32'hF0F0_F0F0; b = 32'h0FF0_0FF0; alu_op = 3'b010; check(32'h00F0_00F0);
        // 或
        a = 32'hF0F0_F0F0; b = 32'h0FF0_0FF0; alu_op = 3'b011; check(32'hFFF0_FFF0);
        // 非法运算码
        alu_op = 3'b111; check(32'd0);

        $display("=== tb_alu done ===");
        $finish;
    end

endmodule
```

## 5. 写文件的三条铁律

1. 文件名 = 模块名，一个文件只有一个 `module`。
2. 端口顺序、名字、位宽**逐字**照抄 `docs/interface.md`。
3. 提交前自己跑一遍 tb，把 `$display` 输出贴进 PR。
