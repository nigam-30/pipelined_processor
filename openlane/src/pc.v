module pc (
    input  wire       clk,
    input  wire       rst,
    input  wire       stall,
    input  wire       halt,
    input  wire       branch_taken,
    input  wire [7:0] branch_target,
    output reg  [7:0] pc_out
);
    always @(posedge clk) begin
        if (rst)
            pc_out <= 8'b0;
        else if (halt)
            pc_out <= pc_out;
        else if (branch_taken)
            pc_out <= branch_target;
        else if (!stall)
            pc_out <= pc_out + 8'd1;
    end
endmodule
