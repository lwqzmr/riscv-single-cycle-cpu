//==========================================================
// 文件名  : dmem.v
// 模块名  : dmem
// 功能    : 256 字 x 32 位数据存储器（RAM），支持小端序字节/半字/整字读写
// 日期    : 2026-12-15
// 接口版本: v2.0（docs/interface.md §2.8）
//==========================================================
`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: changbohan
// 
// Create Date: 2026/12/08 14:33:19
// Design Name:dmem.v 
// Module Name: dmem
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description:  64 字 x 32 位数据存储器（RAM），组合读、上升沿写
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [2:0]  mem_op,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    localparam [2:0] MEM_B  = 3'b000;  // lb / sb
    localparam [2:0] MEM_H  = 3'b001;  // lh / sh
    localparam [2:0] MEM_W  = 3'b010;  // lw / sw
    localparam [2:0] MEM_BU = 3'b100;  // lbu
    localparam [2:0] MEM_HU = 3'b101;  // lhu

    reg [31:0] mem [0:255];

    integer i;

    initial begin
        for (i = 0; i < 256; i = i + 1) begin
            mem[i] = 32'd0;
        end
    end

    wire [7:0]  widx      = addr[9:2];
    wire [1:0]  boff      = addr[1:0];
    wire [31:0] word_data = mem[widx];

    reg  [7:0]  byte_val;
    reg  [15:0] half_val;

    // 组合读：小端序截取字节/半字并做符号或零扩展
    always @(*) begin
        case (boff)
            2'b00: byte_val = word_data[7:0];
            2'b01: byte_val = word_data[15:8];
            2'b10: byte_val = word_data[23:16];
            2'b11: byte_val = word_data[31:24];
        endcase

        half_val = boff[1] ? word_data[31:16] : word_data[15:0];

        case (mem_op)
            MEM_B  : rdata = {{24{byte_val[7]}},  byte_val};
            MEM_H  : rdata = {{16{half_val[15]}}, half_val};
            MEM_W  : rdata = word_data;
            MEM_BU : rdata = {24'd0, byte_val};
            MEM_HU : rdata = {16'd0, half_val};
            default: rdata = word_data;
        endcase
    end

    // 时序写：上升沿按 mem_op 与 addr[1:0] 只写目标字节/半字/整字
    always @(posedge clk) begin
        if (mem_we) begin
            case (mem_op)
                MEM_B: begin
                    case (boff)
                        2'b00: mem[widx][7:0]   <= wdata[7:0];
                        2'b01: mem[widx][15:8]  <= wdata[7:0];
                        2'b10: mem[widx][23:16] <= wdata[7:0];
                        2'b11: mem[widx][31:24] <= wdata[7:0];
                    endcase
                end
                MEM_H: begin
                    if (boff[1]) begin
                        mem[widx][31:16] <= wdata[15:0];
                    end else begin
                        mem[widx][15:0]  <= wdata[15:0];
                    end
                end
                MEM_W: begin
                    mem[widx] <= wdata;
                end
                default: ;
            endcase
        end
    end

module dmem (     input  wire        clk,  
   input  wire        mem_we,
        input  wire [31:0] addr,    
         input  wire [31:0] wdata,  
            output wire [31:0] rdata );  
                reg [31:0] mem [0:1023];  
                    assign rdata = mem[addr[11:2]];   
                       always @(posedge clk) begin  
                              if (mem_we) begin    
                                       mem[addr[11:2]] <= wdata;     
                                           end   
                                             end 
endmodule
