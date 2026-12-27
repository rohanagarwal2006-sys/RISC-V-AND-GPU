module alu_control (
    input      [1:0] alu_op,      // from the control unit
    input      [2:0] funct3,      // instr[14:12]
    input            funct7_5,    // instr[30]
    output reg [3:0] ctrl
);
    always @* begin
        ctrl = 4'b0000;                                   // default: ADD
        if (alu_op[1]) begin                              // R-type or I-type
            case (funct3)
                3'b000: ctrl = (alu_op == 2'b10 && funct7_5) ? 4'b0001   // SUB (R-type only)
                                                             : 4'b0000;  // ADD / ADDI
                3'b001: ctrl = 4'b0101;                                  // SLL / SLLI
                3'b010: ctrl = 4'b1000;                                  // SLT / SLTI
                3'b011: ctrl = 4'b1001;                                  // SLTU / SLTIU
                3'b100: ctrl = 4'b0100;                                  // XOR / XORI
                3'b101: ctrl = funct7_5 ? 4'b0111 : 4'b0110;             // SRA / SRL
                3'b110: ctrl = 4'b0011;                                  // OR / ORI
                3'b111: ctrl = 4'b0010;                                  // AND / ANDI
            endcase
        end
    end
endmodule