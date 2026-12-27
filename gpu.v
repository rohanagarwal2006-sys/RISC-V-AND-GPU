// Pixel GPU (Phase 6): 64 x 48 framebuffer, 3-bit colour, rectangle fill, clear,
// busy flag, frame counter and button input.
//
// Register map (GPU base address 0x400):
//   0x400  X        write/read
//   0x404  Y        write/read
//   0x408  COLOR    write/read (low 3 bits)
//   0x40C  CMD      write: 1 = draw one pixel at (X,Y)
//                          2 = fill a W x H rectangle with its corner at (X,Y)
//                          3 = clear the whole screen (colour 0)
//   0x410  STATUS   read:  bit 0 = BUSY (a rectangle/clear is being painted)
//   0x414  W        write/read
//   0x418  H        write/read
//   0x41C  FRAME    read:  counts up once every FRAME_CYCLES clock cycles
//   0x420  BUTTONS  read:  the 4 button inputs
// Commands written while BUSY are ignored.
module gpu #(parameter FRAME_CYCLES = 5000) (
    input             clk,
    input             rst,
    input             we,
    input      [31:0] addr,
    input      [31:0] wd,
    output reg [31:0] rd,
    input      [3:0]  buttons
);
    reg [2:0]  fb [0:3071];                 // framebuffer, index = y*64 + x

    // registers the CPU can write
    reg [31:0] reg_x, reg_y, reg_w, reg_h;
    reg [2:0]  reg_color;

    // frame timer
    reg [31:0] tick, frame_cnt;

    // painting engine: a private copy of the command, so the CPU may change
    // the registers while a rectangle is being painted
    reg        busy;
    reg [31:0] fx, fy, fw, fh;              // rectangle corner and size
    reg [31:0] cx, cy;                      // offset of the pixel being painted
    reg [2:0]  fcolor;

    integer i;
    initial for (i = 0; i < 3072; i = i + 1) fb[i] = 3'd0;   // simulation only

    wire [3:0]  sel      = addr[5:2];                         // which register
    wire        in_range = (reg_x < 32'd64) && (reg_y < 32'd48);
    wire [31:0] px       = fx + cx;
    wire [31:0] py       = fy + cy;
    wire        pix_ok   = (px < 32'd64) && (py < 32'd48);    // clip to the screen

    always @(posedge clk) begin
        if (rst) begin
            busy <= 1'b0;  tick <= 32'd0;  frame_cnt <= 32'd0;
            reg_x <= 32'd0;  reg_y <= 32'd0;  reg_w <= 32'd0;  reg_h <= 32'd0;
            reg_color <= 3'd0;
            fx <= 32'd0;  fy <= 32'd0;  fw <= 32'd0;  fh <= 32'd0;
            cx <= 32'd0;  cy <= 32'd0;  fcolor <= 3'd0;
        end else begin
            // ---- frame timer ----
            if (tick == FRAME_CYCLES - 1) begin
                tick <= 32'd0;
                frame_cnt <= frame_cnt + 32'd1;
            end else
                tick <= tick + 32'd1;

            // ---- register writes from the CPU ----
            if (we) begin
                case (sel)
                    4'd0: reg_x     <= wd;
                    4'd1: reg_y     <= wd;
                    4'd2: reg_color <= wd[2:0];
                    4'd5: reg_w     <= wd;
                    4'd6: reg_h     <= wd;
                    4'd3: if (!busy) begin                       // CMD
                        case (wd[1:0])
                            2'd1: if (in_range)                  // one pixel, immediately
                                      fb[{reg_y[5:0], reg_x[5:0]}] <= reg_color;
                            2'd2: if (reg_w != 32'd0 && reg_h != 32'd0) begin   // rectangle
                                      fx <= reg_x;  fy <= reg_y;
                                      fw <= reg_w;  fh <= reg_h;
                                      fcolor <= reg_color;
                                      cx <= 32'd0;  cy <= 32'd0;
                                      busy <= 1'b1;
                                  end
                            2'd3: begin                          // clear screen
                                      fx <= 32'd0;  fy <= 32'd0;
                                      fw <= 32'd64; fh <= 32'd48;
                                      fcolor <= 3'd0;
                                      cx <= 32'd0;  cy <= 32'd0;
                                      busy <= 1'b1;
                                  end
                            default: ;
                        endcase
                    end
                    default: ;
                endcase
            end

            // ---- painting engine: one pixel per clock ----
            if (busy) begin
                if (pix_ok) fb[{py[5:0], px[5:0]}] <= fcolor;
                if (cx == fw - 32'd1) begin                      // end of a row
                    cx <= 32'd0;
                    if (cy == fh - 32'd1) busy <= 1'b0;          // last row: done
                    else                  cy <= cy + 32'd1;
                end else
                    cx <= cx + 32'd1;
            end
        end
    end

    // ---- reads (instant) ----
    always @* begin
        case (sel)
            4'd0:    rd = reg_x;
            4'd1:    rd = reg_y;
            4'd2:    rd = {29'b0, reg_color};
            4'd4:    rd = {31'b0, busy};
            4'd5:    rd = reg_w;
            4'd6:    rd = reg_h;
            4'd7:    rd = frame_cnt;
            4'd8:    rd = {28'b0, buttons};
            default: rd = 32'd0;
        endcase
    end
endmodule