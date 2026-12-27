module control (
    input      [6:0] opcode,
    output reg       reg_write,   // write result into rd
    output reg       alu_src_b,   // 0 = rs2, 1 = immediate
    output reg       mem_write,   // store
    output reg       branch,      // conditional branch
    output reg       jump,        // jal
    output reg       jalr,        // jalr
    output reg [1:0] wb_sel,      // 0 = ALU result, 1 = load data, 2 = PC+4
    output reg [2:0] imm_sel,     // 0 = I, 1 = S, 2 = B, 4 = J
    output reg [1:0] alu_op       // 00 add, 10 R-type, 11 I-type
);
    always @* begin
        // defaults: do nothing (also what unsupported opcodes get)
        reg_write = 1'b0;  alu_src_b = 1'b0;  mem_write = 1'b0;
        branch    = 1'b0;  jump      = 1'b0;  jalr      = 1'b0;
        wb_sel    = 2'd0;  imm_sel   = 3'd0;  alu_op    = 2'b00;

        case (opcode)
            7'b0110011: begin reg_write = 1; alu_op = 2'b10; end                            // R-type
            7'b0010011: begin reg_write = 1; alu_src_b = 1; alu_op = 2'b11; end             // I-type ALU
            7'b0000011: begin reg_write = 1; alu_src_b = 1; wb_sel = 2'd1; end              // lw
            7'b0100011: begin alu_src_b = 1; mem_write = 1; imm_sel = 3'd1; end             // sw
            7'b1100011: begin branch = 1; imm_sel = 3'd2; end                               // branches
            7'b1101111: begin reg_write = 1; jump = 1; wb_sel = 2'd2; imm_sel = 3'd4; end   // jal
            7'b1100111: begin reg_write = 1; jalr = 1; alu_src_b = 1; wb_sel = 2'd2; end    // jalr
            default: ;
        endcase
    end
endmodule