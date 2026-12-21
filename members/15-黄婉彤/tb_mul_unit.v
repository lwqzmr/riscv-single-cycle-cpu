`timescale 1ns / 1ps

module tb_mul_unit;

    reg  [31:0] a;
    reg  [31:0] b;
    reg  [2:0]  mul_op;
    wire [31:0] y;

    integer error_count;
    integer test_count;

    mul_unit uut (
        .a(a),
        .b(b),
        .mul_op(mul_op),
        .y(y)
    );

    task check;
        input [127:0] name;
        input [31:0] expected;
        begin
            test_count = test_count + 1;
            if (y !== expected) begin
                error_count = error_count + 1;
                $display("FAIL: %0s", name);
                $display("  a=%h b=%h op=%b", a, b, mul_op);
                $display("  expected=%h got=%h", expected, y);
            end else begin
                $display("PASS: %0s -> %h", name, y);
            end
        end
    endtask

    initial begin
        error_count = 0;
        test_count = 0;

        // mul
        mul_op = 3'b000;

        a = 32'd3;
        b = 32'd4;
        #1;
        check("mul positive", 32'd12);

        a = 32'hFFFFFFFC; // -4
        b = 32'd5;
        #1;
        check("mul negative", 32'hFFFFFFEC); // -20

        a = 32'hFFFFFFFE; // -2
        b = 32'hFFFFFFFE; // -2
        #1;
        check("mul negative x negative", 32'd4);

        // mulh
        mul_op = 3'b001;

        a = 32'h7FFFFFFF;
        b = 32'h7FFFFFFF;
        #1;
        check("mulh signed max", 32'h3FFFFFFF);

        a = 32'h80000000; // -2^31
        b = 32'h80000000; // -2^31
        #1;
        check("mulh signed min", 32'h40000000);

        // mulhsu
        mul_op = 3'b010;

        a = 32'h80000000; // -2^31
        b = 32'h00000002;
        #1;
        check("mulhsu negative x unsigned", 32'hC0000000);

        a = 32'h00000002;
        b = 32'hFFFFFFFF;
        #1;
        check("mulhsu positive x unsigned", 32'h00000001);

        // mulhu
        mul_op = 3'b011;

        a = 32'hFFFFFFFF;
        b = 32'hFFFFFFFF;
        #1;
        check("mulhu unsigned max", 32'hFFFFFFFE);

        // div
        mul_op = 3'b100;

        a = 32'd20;
        b = 32'd4;
        #1;
        check("div positive", 32'd5);

        a = 32'hFFFFFFEC; // -20
        b = 32'd4;
        #1;
        check("div negative", 32'hFFFFFFFB); // -5

        a = 32'd20;
        b = 32'hFFFFFFFC; // -4
        #1;
        check("div positive / negative", 32'hFFFFFFFB);

        a = 32'd10;
        b = 32'd0;
        #1;
        check("div divide by zero", 32'hFFFFFFFF);

        a = 32'h80000000;
        b = 32'hFFFFFFFF;
        #1;
        check("div overflow", 32'h80000000);

        // divu
        mul_op = 3'b101;

        a = 32'd20;
        b = 32'd4;
        #1;
        check("divu normal", 32'd5);

        a = 32'hFFFFFFF0;
        b = 32'd4;
        #1;
        check("divu large", 32'h3FFFFFFC);

        a = 32'd10;
        b = 32'd0;
        #1;
        check("divu divide by zero", 32'hFFFFFFFF);

        // rem
        mul_op = 3'b110;

        a = 32'd20;
        b = 32'd6;
        #1;
        check("rem positive", 32'd2);

        a = 32'hFFFFFFEC; // -20
        b = 32'd6;
        #1;
        check("rem negative dividend", 32'hFFFFFFFA); // -2

        a = 32'd10;
        b = 32'd0;
        #1;
        check("rem divide by zero", 32'd10);

        a = 32'h80000000;
        b = 32'hFFFFFFFF;
        #1;
        check("rem overflow", 32'h00000000);

        // remu
        mul_op = 3'b111;

        a = 32'd20;
        b = 32'd6;
        #1;
        check("remu normal", 32'd2);

        a = 32'hFFFFFFF0;
        b = 32'd6;
        #1;
        check("remu large", 32'h00000004);

        a = 32'd10;
        b = 32'd0;
        #1;
        check("remu divide by zero", 32'd10);

        if (error_count == 0) begin
            $display("=== tb_mul_unit PASS: 0 error ===");
        end else begin
            $display("=== tb_mul_unit FAIL: %0d error ===", error_count);
        end

        $finish;
    end

endmodule
