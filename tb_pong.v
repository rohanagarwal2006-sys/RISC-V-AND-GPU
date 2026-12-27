`timescale 1ns/1ps
// Phase 7 testbench: plays Pong.
//  - a "player bot" presses the left paddle's buttons (it follows the ball),
//    and later stops pressing so that the computer scores too
//  - once per frame it checks the game state and compares the picture with it
module tb_pong;
    parameter FRAME_CYCLES = 4000;

    reg        clk = 0;
    reg        rst = 1;
    reg  [3:0] buttons = 4'b0000;

    soc_top #(.HEX_FILE("pong.hex"), .FRAME_CYCLES(FRAME_CYCLES))
        dut (.clk(clk), .rst(rst), .buttons(buttons));

    always #5 clk = ~clk;

    // ---- shortcuts into the design ----
    wire [31:0] r_bx = dut.u_cpu.u_rf.regs[1];
    wire [31:0] r_by = dut.u_cpu.u_rf.regs[2];
    wire [31:0] r_dx = dut.u_cpu.u_rf.regs[3];
    wire [31:0] r_dy = dut.u_cpu.u_rf.regs[4];
    wire [31:0] r_pl = dut.u_cpu.u_rf.regs[5];
    wire [31:0] r_pr = dut.u_cpu.u_rf.regs[6];
    wire [31:0] r_sl = dut.u_cpu.u_rf.regs[7];
    wire [31:0] r_sr = dut.u_cpu.u_rf.regs[8];

    integer bx, by, dx, dy, pl, pr, sl, sr;
    integer prev_dx = 1, prev_dy = 1, prev_sl = 0, prev_sr = 0;
    integer frames = 0;
    integer errors = 0;
    integer left_hits = 0, right_hits = 0, wall_hits = 0;
    integer x, y;
    reg     idle = 0;                    // player bot stops pressing buttons
    reg     done = 0;
    reg [2:0] exp_px;
    integer fd, k;
    initial fd = $fopen("frames.txt", "w");

    // text picture of the screen
    task dump_frame;
        begin
            $display("---------------- frame %0d ----------------", frames);
            for (y = 0; y < 48; y = y + 1) begin
                for (x = 0; x < 64; x = x + 1) begin
                    if (dut.u_gpu.fb[y*64 + x] == 3'd0) $write(".");
                    else                                $write("%0d", dut.u_gpu.fb[y*64 + x]);
                end
                $write("\n");
            end
        end
    endtask

    // what the picture should contain, given the game state
    function [2:0] expected_pixel(input integer px, input integer py);
        begin
            expected_pixel = 3'd0;
            if (px >= 2  && px <= 3  && py >= pl && py <= pl + 7) expected_pixel = 3'd2;
            if (px >= 60 && px <= 61 && py >= pr && py <= pr + 7) expected_pixel = 3'd2;
            if (px >= bx && px <= bx + 1 && py >= by && py <= by + 1) expected_pixel = 3'd7;
        end
    endfunction

    // once per frame, just before the frame tick: the CPU has finished drawing
    always @(posedge clk) begin
        if (!rst && !done && dut.u_gpu.tick == FRAME_CYCLES - 10) begin
            frames = frames + 1;
            bx = r_bx;  by = r_by;  dx = r_dx;  dy = r_dy;
            pl = r_pl;  pr = r_pr;  sl = r_sl;  sr = r_sr;
				            // ---- save this frame for the viewer ----
            $fwrite(fd, "%0d %0d %0d ", frames, sl, sr);
            for (k = 0; k < 3072; k = k + 1) $fwrite(fd, "%0d", dut.u_gpu.fb[k]);
            $fwrite(fd, "\n");

          

            // ---- game rules ----
            if (bx < 0 || bx > 62 || by < 0 || by > 46) begin
                $display("FAIL: frame %0d: ball out of range (%0d,%0d)", frames, bx, by);
                errors = errors + 1;
            end
            if (pl < 0 || pl > 40 || pr < 0 || pr > 40) begin
                $display("FAIL: frame %0d: paddle out of range (L=%0d R=%0d)", frames, pl, pr);
                errors = errors + 1;
            end
            if (dut.u_dmem.mem[0] !== sl || dut.u_dmem.mem[1] !== sr) begin
                $display("FAIL: frame %0d: scores in RAM (%0d,%0d) differ from game (%0d,%0d)",
                         frames, dut.u_dmem.mem[0], dut.u_dmem.mem[1], sl, sr);
                errors = errors + 1;
            end

            // ---- events ----
            if (prev_dx == -1 && dx ==  1 && bx == 4)  left_hits  = left_hits + 1;
            if (prev_dx ==  1 && dx == -1 && bx == 58) right_hits = right_hits + 1;
            if (prev_dy != dy)                         wall_hits  = wall_hits + 1;
            if (sl != prev_sl || sr != prev_sr) begin
                $display("frame %0d: SCORE  left %0d - right %0d", frames, sl, sr);
                if (sl + sr == 1) dump_frame;
            end

            // ---- picture must match the game state ----
            if (frames % 5 == 0) begin
                for (y = 0; y < 48; y = y + 1)
                    for (x = 0; x < 64; x = x + 1) begin
                        exp_px = expected_pixel(x, y);
                        if (dut.u_gpu.fb[y*64 + x] !== exp_px) begin
                            if (errors < 10)
                                $display("FAIL: frame %0d pixel (%0d,%0d) = %0d, expected %0d",
                                         frames, x, y, dut.u_gpu.fb[y*64 + x], exp_px);
                            errors = errors + 1;
                        end
                    end
            end

            if (frames % 25 == 0)
                $display("frame %0d: ball=(%0d,%0d) dir=(%0d,%0d) paddles L=%0d R=%0d score %0d-%0d",
                         frames, bx, by, dx, dy, pl, pr, sl, sr);
            if (frames == 40) dump_frame;

            // ---- player bot: follow the ball until the computer has missed once and
            //      both paddles have hit the ball, then stop pressing ----
            if (sl >= 1 && left_hits >= 1 && right_hits >= 1) idle = 1;
            buttons = 4'b0000;
            if (!idle) begin
                if (by < pl + 3)      buttons[0] = 1'b1;     // up
                else if (by > pl + 3) buttons[1] = 1'b1;     // down
            end

            prev_dx = dx;  prev_dy = dy;  prev_sl = sl;  prev_sr = sr;

            if ((idle && sr >= 1) || frames >= 1500) done = 1;
        end
    end

    initial begin
        #12 rst = 0;
        wait (done);
        repeat (3) @(posedge clk);
        dump_frame;
        $fclose(fd);
        $display("---------------- summary ----------------");
        $display("frames played   : %0d", frames);
        $display("left paddle hits: %0d", left_hits);
        $display("right paddle hits: %0d", right_hits);
        $display("wall bounces    : %0d", wall_hits);
        $display("final score     : left %0d - right %0d", sl, sr);

        if (left_hits  < 1) begin $display("FAIL: the left paddle never hit the ball");  errors = errors + 1; end
        if (right_hits < 1) begin $display("FAIL: the right paddle never hit the ball"); errors = errors + 1; end
        if (wall_hits  < 2) begin $display("FAIL: the ball never bounced off a wall");   errors = errors + 1; end
        if (sl < 1)         begin $display("FAIL: the left player never scored");        errors = errors + 1; end
        if (sr < 1)         begin $display("FAIL: the right player never scored");       errors = errors + 1; end

        if (errors == 0) $display("PASS: Pong works (%0d frames)", frames);
        else             $display("FAILED: %0d error(s)", errors);
        $stop;
    end
endmodule