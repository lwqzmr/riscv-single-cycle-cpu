 // ============================================================================
// 文件名   : dmem.v
// 模块名   : dmem
// 功能     : 256 字 x 32 位数据存储器（RAM），新增 mem_op[2:0] 实现小端序
//            sb / sh / sw 与 lb / lbu / lh / lhu / lw
// 日期     : 2026-12-15
// 接口版本 : v2.0 (docs/interface.md §2.8)
// ============================================================================
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////
// Company:
// Engineer: changbohan
//
// Create Date: 2026/12/08 14:33:19
// Design Name: dmem.v
// Module Name: dmem
// Project Name:
// Target Devices:
// Tool Versions:
// Description: 256 字 x 32 位数据存储器（RAM），支持小端序字节/半字/字访问
// ============================================================================

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [2:0]  mem_op,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    reg [31:0] mem [0:255];

    localparam OP_LB  = 3'b000;
    localparam OP_LH  = 3'b001;
    localparam OP_LW  = 3'b010;
    localparam OP_LBU = 3'b011;
    localparam OP_LHU = 3'b100;
    localparam OP_SB  = 3'b101;
    localparam OP_SH  = 3'b110;
    localparam OP_SW  = 3'b111;

    integer i;

    wire [31:0] word_data;
    assign word_data = mem[addr[9:2]];

    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            mem[i] = 32'd0;
        end
    end

    always @(*) begin
        rdata = 32'd0;

        case (mem_op)
            OP_LW: begin
                rdata = word_data;
            end

            OP_LH: begin
                if (addr[1] == 1'b0)
                    rdata = {{16{word_data[15]}}, word_data[15:0]};
                else
                    rdata = {{16{word_data[31]}}, word_data[31:16]};
            end

            OP_LHU: begin
                if (addr[1] == 1'b0)
                    rdata = {16'd0, word_data[15:0]};
                else
                    rdata = {16'd0, word_data[31:16]};
            end

            OP_LB: begin
                case (addr[1:0])
                    2'b00: rdata = {{24{word_data[7]}},  word_data[7:0]};
                    2'b01: rdata = {{24{word_data[15]}}, word_data[15:8]};
                    2'b10: rdata = {{24{word_data[23]}}, word_data[23:16]};
                    2'b11: rdata = {{24{word_data[31]}}, word_data[31:24]};
                endcase
            end

            OP_LBU: begin
                case (addr[1:0])
                    2'b00: rdata = {24'd0, word_data[7:0]};
                    2'b01: rdata = {24'd0, word_data[15:8]};
                    2'b10: rdata = {24'd0, word_data[23:16]};
                    2'b11: rdata = {24'd0, word_data[31:24]};
                endcase
            end

            default: begin
                rdata = 32'd0;
            end
        endcase
    end

    always @(posedge clk) begin
        if (mem_we) begin
            case (mem_op)
                OP_SW: begin
                    mem[addr[9:2]] <= wdata;
                end

                OP_SH: begin
                    if (addr[1] == 1'b0)
                        mem[addr[9:2]][15:0]  <= wdata[15:0];
                    else
                        mem[addr[9:2]][31:16] <= wdata[15:0];
                end

                OP_SB: begin
                    case (addr[1:0])
                        2'b00: mem[addr[9:2]][7:0]   <= wdata[7:0];
                        2'b01: mem[addr[9:2]][15:8]  <= wdata[7:0];
                        2'b10: mem[addr[9:2]][23:16] <= wdata[7:0];
                        2'b11: mem[addr[9:2]][31:24] <= wdata[7:0];
                    endcase
                end

                default: begin
                end
            endcase
        end
    end

endmodule
