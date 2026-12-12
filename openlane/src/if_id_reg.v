module if_id_reg (
    input  wire       clk,
    input  wire       rst,
    input  wire       en,        // low-power halt clock-enable
    input  wire       stall,     // hold current value
    input  wire       flush,     // insert bubble (NOP)
    input  wire [7:0] pc_in,
    input  wire [7:0] instr_in,
    output reg  [7:0] pc_out,
    output reg  [7:0] instr_out
);

    always @(posedge clk) begin
        if (rst) begin
            pc_out    <= 8'b0;
            instr_out <= 8'b0;
        end else if (en) begin
            if (flush) begin
                pc_out    <= 8'b0;
                instr_out <= 8'b0;
            end else if (!stall) begin
                pc_out    <= pc_in;
                instr_out <= instr_in;
            end
        end
    end

endmodule
