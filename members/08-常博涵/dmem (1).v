`timescale 1ns / 1ps

module dmem (
    input  wire        clk,
    input  wire        mem_we,
    input  wire [2:0]  mem_op,
    input  wire [31:0] addr,
    input  wire [31:0] wdata,
    output reg  [31:0] rdata
);

    reg [31:0] mem [0:255];

    localparam F3_B   = 3'b000;
    localparam F3_H   = 3'b001;
    localparam F3_W   = 3'b010;
    localparam F3_LBU = 3'b100;
    localparam F3_LHU = 3'b101;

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
            F3_W: begin
                rdata = word_data;
            end

            F3_H: begin
                if (addr[1] == 1'b0)
                    rdata = {{16{word_data[15]}}, word_data[15:0]};
                else
                    rdata = {{16{word_data[31]}}, word_data[31:16]};
            end

            F3_LHU: begin
                if (addr[1] == 1'b0)
                    rdata = {16'd0, word_data[15:0]};
                else
                    rdata = {16'd0, word_data[31:16]};
            end

            F3_B: begin
                case (addr[1:0])
                    2'b00: rdata = {{24{word_data[7]}},  word_data[7:0]};
                    2'b01: rdata = {{24{word_data[15]}}, word_data[15:8]};
                    2'b10: rdata = {{24{word_data[23]}}, word_data[23:16]};
                    2'b11: rdata = {{24{word_data[31]}}, word_data[31:24]};
                endcase
            end

            F3_LBU: begin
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
                F3_W: begin
                    mem[addr[9:2]] <= wdata;
                end

                F3_H: begin
                    if (addr[1] == 1'b0)
                        mem[addr[9:2]][15:0]  <= wdata[15:0];
                    else
                        mem[addr[9:2]][31:16] <= wdata[15:0];
                end

                F3_B: begin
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