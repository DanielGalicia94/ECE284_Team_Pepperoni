// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// OPTIMIZATION 3: DOUBLE-BUFFERED PE (Ch.9 pp. 2-4: overlap phases / double buffering)
// Base OS: the array must STOP computing while it drains, because the finished psums leave
// through the same out_s wires that carry the weights down.
// Here every PE has a second ("shadow") psum register d_q and its own drain wires in_d/out_d:
//  * inst_w[0] ("first") marks the first time step of a new pass. It travels with the data,
//    exactly like execute, so each PE sees it at the right moment despite the skew.
//  * On "first", the finished sum moves c_q -> d_q, and c_q restarts with the new product
//    (the MAC adds 0 instead of c_q). No separate clear is needed.
//  * "first" with execute = 0 is a flush: c_q -> d_q, c_q <- 0 (used after the last pass).
//  * drain shifts the d_q chain down into the OFIFO while c_q keeps computing the next pass.
module mac_tile (clk, out_s, in_w, out_e, in_n, inst_w, inst_e, reset, drain, in_d, out_d);

parameter bw = 4;
parameter psum_bw = 16;

output [psum_bw-1:0] out_s;    // weight going south (always, also while draining)
input  [bw-1:0] in_w;
output [bw-1:0] out_e;
input  [1:0] inst_w;           // inst[1]: execute, inst[0]: first step of a new pass (NEW meaning)
output [1:0] inst_e;
input  [psum_bw-1:0] in_n;
input  clk;
input  reset;
input  drain;                  // 1 = shift the shadow registers d_q down
input  [psum_bw-1:0] in_d;     // NEW: drain chain from the PE above
output [psum_bw-1:0] out_d;    // NEW: drain chain to the PE below

reg [bw-1:0] a_q;
reg [bw-1:0] b_q;
reg [psum_bw-1:0] c_q;         // working psum (accumulating the current pass)
reg [psum_bw-1:0] d_q;         // NEW: shadow psum (finished result of the previous pass)
reg [1:0] inst_q;

wire [psum_bw-1:0] mac_out;
wire [psum_bw-1:0] c_in = inst_q[0] ? {psum_bw{1'b0}} : c_q;   // NEW: new pass starts from 0

assign out_s  = {{(psum_bw-bw){b_q[bw-1]}}, b_q};
assign out_e  = a_q;
assign inst_e = inst_q;
assign out_d  = d_q;

always @(posedge clk) begin
  if (reset) begin
    a_q <= 0; b_q <= 0; c_q <= 0; d_q <= 0; inst_q <= 0;
  end
  else begin
    a_q    <= in_w;                      // compute never stops for draining
    b_q    <= in_n[bw-1:0];
    inst_q <= inst_w;

    if (inst_q[1])      c_q <= mac_out;  // accumulate (restarts from 0 on "first")
    else if (inst_q[0]) c_q <= 0;        // flush

    if (inst_q[0])      d_q <= c_q;      // hand the finished sum to the shadow register
    else if (drain)     d_q <= in_d;     // shift the shadow registers down
  end
end

mac #(.bw(bw), .psum_bw(psum_bw)) mac_instance (
  .a(a_q),
  .b(b_q),
  .c(c_in),
  .out(mac_out)
);

`ifdef ACT_COUNT
// ---- Simulation-only activity counters (ACT_COUNT is defined only in core_tb.v; Quartus never sees this) ----
wire [bw-1:0] dbg_mul_a = a_q;
wire [bw-1:0] dbg_mul_b = b_q;
reg [bw-1:0] a_prev = 0, b_prev = 0, ma_prev = 0, mb_prev = 0;
reg [psum_bw-1:0] c_prev = 0, s_prev = 0, d_prev = 0;
// counts 1-bits; unknown (x) bits before real data arrives are not counted
function integer pop; input [31:0] v; integer k; begin pop = 0; for (k=0; k<32; k=k+1) pop = pop + (v[k] === 1'b1); end endfunction
always @(negedge clk) begin
  if (!reset) begin
    core_tb.tog_ab  = core_tb.tog_ab  + pop(a_q ^ a_prev) + pop(b_q ^ b_prev);          // a/b register bit flips
    core_tb.tog_c   = core_tb.tog_c   + pop(c_q ^ c_prev) + pop(d_q ^ d_prev);          // psum + shadow register bit flips
    core_tb.tog_mul = core_tb.tog_mul + pop(dbg_mul_a ^ ma_prev) + pop(dbg_mul_b ^ mb_prev); // multiplier input flips
    core_tb.tog_sum = core_tb.tog_sum + pop(mac_out ^ s_prev);                          // adder output flips
  end
  a_prev = a_q; b_prev = b_q; c_prev = c_q; d_prev = d_q; ma_prev = dbg_mul_a; mb_prev = dbg_mul_b; s_prev = mac_out;
end
always @(posedge clk) if (!reset && inst_q[1]) core_tb.mac_ops = core_tb.mac_ops + 1;   // psum updates
`endif

endmodule
