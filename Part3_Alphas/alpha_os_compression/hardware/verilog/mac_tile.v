// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission 
module mac_tile (clk, out_s, in_w, out_e, in_n, inst_w, inst_e, reset, drain);

parameter bw = 4;
parameter psum_bw = 16;

output [psum_bw-1:0] out_s;
input  [bw-1:0] in_w;
output [bw-1:0] out_e; 
input  [1:0] inst_w;   // inst[1]:execute, inst[0]: kernel loading
output [1:0] inst_e;
input  [psum_bw-1:0] in_n;
input  clk;
input  reset;
input drain; //drain=1=> sending psum_q down. drain=0 => sending the

reg [bw-1:0] a_q;
reg [bw-1:0] b_q;
reg [psum_bw-1:0] c_q; //stores incoming partial sum
 //Before in WS: Controls whether a weight can be loaded. Now in OS: Controls whether an output/psum can be loaded
reg [1:0] inst_q;  //Stores the instruction for next PE

wire [psum_bw-1:0] mac_out;

assign out_s = drain ? c_q : {{(psum_bw-bw){b_q[bw-1]}}, b_q};   //Before in WS: Sends MAC result (partial sum) to the PE below. Now in OS: Sends the weights below
assign out_e = a_q;  //Sends activations to the PE on the right
assign inst_e = inst_q;   //Sends instruction to the PE on the right

always @(posedge clk) begin
        if (reset) begin
                a_q <= 0;     //When reset is active, all the data registers become zero. 
                b_q <= 0;
                c_q <=0;
                inst_q <= 0;       // all the instructions are cleared
        end 
        else begin
                if (drain==0) begin  //drain=0 => normal execution of OS.
                        a_q<=in_w;
                        b_q<=in_n[bw-1:0];
                        if (inst_q[1]) c_q<=mac_out;
                        inst_q<=inst_w;
                end
                else begin
                        //If drain==1, computation is finished. We need to get the results out.
                        //a_q no longer needed for MAC computation.
                        //b_q no longer needed for MAC computation.
                        //c_q receives partial sum from in_n;
                        //out_s sends partial sum c_q downwards. 
                        c_q<=in_n;

                end
        end

               

end

mac #(.bw(bw), .psum_bw(psum_bw)) mac_instance (
        .a(a_q), 
        .b(b_q),
        .c(c_q),
	.out(mac_out)
); 

`ifdef ACT_COUNT
// ---- Simulation-only activity counters (ACT_COUNT is defined only in core_tb.v; Quartus never sees this) ----
wire [bw-1:0] dbg_mul_a = a_q;
wire [bw-1:0] dbg_mul_b = b_q;
reg [bw-1:0] a_prev = 0, b_prev = 0, ma_prev = 0, mb_prev = 0;
reg [psum_bw-1:0] c_prev = 0, s_prev = 0;
// counts 1-bits; unknown (x) bits before real data arrives are not counted
function integer pop; input [31:0] v; integer k; begin pop = 0; for (k=0; k<32; k=k+1) pop = pop + (v[k] === 1'b1); end endfunction
always @(negedge clk) begin
  if (!reset) begin
    core_tb.tog_ab  = core_tb.tog_ab  + pop(a_q ^ a_prev) + pop(b_q ^ b_prev);          // a/b register bit flips
    core_tb.tog_c   = core_tb.tog_c   + pop(c_q ^ c_prev);                              // psum register bit flips
    core_tb.tog_mul = core_tb.tog_mul + pop(dbg_mul_a ^ ma_prev) + pop(dbg_mul_b ^ mb_prev); // multiplier input flips
    core_tb.tog_sum = core_tb.tog_sum + pop(mac_out ^ s_prev);                          // adder output flips
  end
  a_prev = a_q; b_prev = b_q; c_prev = c_q; ma_prev = dbg_mul_a; mb_prev = dbg_mul_b; s_prev = mac_out;
end
always @(posedge clk) if (!reset && !drain && inst_q[1]) core_tb.mac_ops = core_tb.mac_ops + 1;   // psum updates
`endif

endmodule
