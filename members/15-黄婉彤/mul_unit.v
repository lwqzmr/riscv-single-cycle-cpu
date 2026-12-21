module mul_unit (
    input  wire [31:0] a,
    input  wire [31:0] b,
    input  wire [2:0]  mul_op,
    output reg  [31:0] y
);

    // 有符号数转换
    wire signed [31:0] sa = a;
    wire signed [31:0] sb = b;

    // 乘法结果
    wire signed [63:0] mul_ss = sa * sb;
    wire signed [63:0] mul_su = sa * $unsigned(b);
    wire        [63:0] mul_uu = $unsigned(a) * $unsigned(b);

    // 除法和取余结果
    reg signed [31:0] div_s;
    reg        [31:0] div_u;
    reg signed [31:0] rem_s;
    reg        [31:0] rem_u;

    always @(*) begin
        case (mul_op)
            3'b000: begin
                // mul：乘积低 32 位
                y = mul_uu[31:0];
            end

            3'b001: begin
                // mulh：有符号 × 有符号，取高 32 位
                y = mul_ss[63:32];
            end

            3'b010: begin
                // mulhsu：有符号 × 无符号，取高 32 位
                y = mul_su[63:32];
            end

            3'b011: begin
                // mulhu：无符号 × 无符号，取高 32 位
                y = mul_uu[63:32];
            end

            3'b100: begin
                // div：有符号除法
                if (b == 32'h0000_0000) begin
                    y = 32'hFFFF_FFFF;
                end else if ((a == 32'h8000_0000) && (b == 32'hFFFF_FFFF)) begin
                    // -2^31 / -1 溢出
                    y = 32'h8000_0000;
                end else begin
                    div_s = sa / sb;
                    y = div_s[31:0];
                end
            end

            3'b101: begin
                // divu：无符号除法
                if (b == 32'h0000_0000) begin
                    y = 32'hFFFF_FFFF;
                end else begin
                    div_u = $unsigned(a) / $unsigned(b);
                    y = div_u;
                end
            end

            3'b110: begin
                // rem：有符号取余
                if (b == 32'h0000_0000) begin
                    y = a;
                end else if ((a == 32'h8000_0000) && (b == 32'hFFFF_FFFF)) begin
                    // -2^31 % -1
                    y = 32'h0000_0000;
                end else begin
                    rem_s = sa % sb;
                    y = rem_s[31:0];
                end
            end

            3'b111: begin
                // remu：无符号取余
                if (b == 32'h0000_0000) begin
                    y = a;
                end else begin
                    rem_u = $unsigned(a) % $unsigned(b);
                    y = rem_u;
                end
            end

            default: begin
                y = 32'h0000_0000;
            end
        endcase
    end

endmodule
