`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer:changbohan 
// 
// Create Date: 2026/12/08 14:35:18
// Design Name: tb_dmem.v
// Module Name: tb_dmem
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: dmem 单元测试：组合读、上升沿写、mem_we 判据、addr[7:2]
// 
// Dependencies: 
// 
// Prevision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////

module tb_dmem(); 
reg         clk;  
reg         mem_we;
reg  [31:0] addr;
reg  [31:0] wdata;
 wire [31:0] rdata;
 integer error_cnt ;
dmem u_dmem ( .clk (clk), .mem_we (mem_we),.addr   (addr),.wdata(wdata), .rdata  (rdata));
initial begin        clk = 0;        
forever #5 clk = ~clk;    
end   
 initial begin              
 mem_we = 0; addr = 0; wdata = 0;error_cnt=0;        #10;            
 addr = 32'h0000_0000; wdata = 32'hAAAA_AAAA; mem_we = 0;        #10;       
 if (rdata !== 32'hxxxxxxxx) begin            
 $display("ERROR: Test 1 Failed!");
  error_cnt = error_cnt + 1;        
end             
addr = 32'h0000_0000; wdata = 32'h1234_5678; mem_we = 1;        #10;
 mem_we = 0; #5;        
 if (rdata !== 32'h1234_5678) begin             
 $display("ERROR: Boundary Test Addr 0 Failed!"); 
 error_cnt = error_cnt + 1;        
  end            
  addr = 32'h0000_0FFC; wdata = 32'hDEAD_BEEF; mem_we = 1;        #10;
   mem_we = 0; #5;       
    if (rdata !== 32'hDEAD_BEEF) begin            
     $display("ERROR: Boundary Test Max Addr Failed!"); 
     error_cnt = error_cnt + 1;        
      end              
      addr = 32'h0000_0004; wdata = 32'h1111_1111; mem_we = 1; #10;        
      addr = 32'h0000_0004; wdata = 32'h2222_2222; #10; mem_we = 0; #5;        
      if (rdata !== 32'h2222_2222) begin             
      $display("ERROR: Same Addr Overwrite Failed!"); 
      error_cnt = error_cnt + 1;         
      end               
      addr = 32'h0000_0008; wdata = 32'h3333_3333; mem_we = 1; #10;
       mem_we = 0;        addr = 32'h0000_0008; #5;       
        if (rdata !== 32'h3333_3333) begin            
         $display("ERROR: Adjacent Data Failed!"); error_cnt = error_cnt + 1;        
          end          #20;        
          if (error_cnt == 0) begin           
           $display("========================================");            
           $display("   PASS: 0 error");            
           $display("========================================");        
           end 
           else begin           
            $display("   FAIL: %0d errors found", error_cnt);        
            end        
            $finish;    
            end
endmodule

