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
