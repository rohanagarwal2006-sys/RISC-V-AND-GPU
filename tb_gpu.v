`timescale 1ns/1ps
// Phase 5 testbench: CPU draws pixels through the GPU registers.
module tb_gpu;
    reg clk = 0;
    reg rst = 1;

        soc_top #(.HEX_FILE("gpu_test.hex")) dut (.clk(clk), .rst(rst), .buttons(4'b0000));
    always #5 clk = ~clk;

    integer errors = 0;
    integer cycles = 0;
    integer x, y;

    // print the framebuffer as text: '.' = colour 0, digit = colour 1..7
    task dump_frame;
        begin
            $display("---------------- frame (64 x 48) ----------------");
            for (y = 0; y < 48; y = y + 1) begin
                for (x = 0; x < 64; x = x + 1) begin
                    if (dut.u_gpu.fb[y*64 + x] == 3'd0) $write(".");
                    else                                $write("%0d", dut.u_gpu.fb[y*64 + x]);
                end
                $write("\n");
            end
            $display("-------------------------------------------------");
        end
    endtask

    task check_px(input integer px, input integer py, input [2:0] expected);
        begin
            if (dut.u_gpu.fb[py*64 + px] !== expected) begin
                $display("FAIL: pixel (%0d,%0d) = %0d, expected %0d",
                         px, py, dut.u_gpu.fb[py*64 + px], expected);
                errors = errors + 1;
            end
        end
    endtask

    task check_mem(input integer word, input [31:0] expected);
        begin
            if (dut.u_dmem.mem[word] !== expected) begin
                $display("FAIL: mem[%0d] = %h, expected %h", word, dut.u_dmem.mem[word], expected);
                errors = errors + 1;
            end
        end
    endtask

    integer k;
    initial begin
        #12 rst = 0;
        while (dut.u_imem.instr !== 32'h0000006F && cycles < 3000) begin
            @(posedge clk);
            cycles = cycles + 1;
        end
        repeat (3) @(posedge clk);

        dump_frame;

        if (cycles >= 3000) begin
            $display("FAIL: timeout");
            errors = errors + 1;
        end

        // corner pixels
        check_px(0, 0, 3'd1);
        check_px(63, 47, 3'd3);
        // horizontal line y=10, x=10..19 colour 7 (and its neighbours stay empty)
        for (k = 10; k < 20; k = k + 1) check_px(k, 10, 3'd7);
        check_px(9, 10, 3'd0);
        check_px(20, 10, 3'd0);
        // vertical line x=30, y=5..14 colour 2
        for (k = 5; k < 15; k = k + 1) check_px(30, k, 3'd2);
        check_px(30, 4, 3'd0);
        check_px(30, 15, 3'd0);
        // out-of-range write (y=74, colour 5) was ignored: it must not alias onto (30,10)
        check_px(30, 10, 3'd2);

        // RAM: sentinel untouched, GPU registers read back correctly
        check_mem(0, 32'd77);
        check_mem(1, 32'd30);   // X register
        check_mem(2, 32'd74);   // Y register
        check_mem(3, 32'd0);    // STATUS

        if (errors == 0) $display("PASS: GPU test passed (%0d cycles)", cycles);
        else             $display("FAILED: %0d error(s)", errors);
        $stop;
    end
endmodule