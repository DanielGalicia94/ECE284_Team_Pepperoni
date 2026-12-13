// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// OPTIMIZATION 1: ZERO-SKIP (Ch.10 pp. 4-5, "PE design for sparsity", guard bits)
// Each activation and weight travels with a 1-bit zero flag ("guard bit").
//  * A zero value is NOT written into a_q / b_q: the register keeps its old bits, so it does not
//    switch, and the flag register a_z / b_z remembers "this value is really zero".
//  * The neighbour receives the flag along with the (stale) bits and treats the value as zero.
//  * If either operand is zero, the PE skips the MAC: c_q holds, and because a_q and b_q held too,
//    both multiplier inputs are forced to 0 (operand isolation), so the multiplier and adder
//    stop switching too, which is the p.5 limitation of plain register gating.
// The result is bit-exact: skipping a product that is zero changes nothing in the sum.
module mac_tile (clk, out_s, in_w, out_e, in_n, inst_w, inst_e, reset, drain,
                 in_w_z, out_e_z, in_n_z, out_s_z);

parameter bw = 4;
parameter psum_bw = 16;

output [psum_bw-1:0] out_s;
input  [bw-1:0] in_w;
output [bw-1:0] out_e;
input  [1:0] inst_w;   // inst[1]: execute, inst[0]: unused in OS
output [1:0] inst_e;
input  [psum_bw-1:0] in_n;
input  clk;
input  reset;
input  drain;          // 1 = shift the finished psums down
input  in_w_z;         // NEW: activation coming from the west is zero
output out_e_z;        // NEW: zero flag passed east with the activation
input  in_n_z;         // NEW: weight coming from the north is zero
output out_s_z;        // NEW: zero flag passed south with the weight

reg [bw-1:0] a_q;
reg [bw-1:0] b_q;
reg [psum_bw-1:0] c_q;
reg [1:0] inst_q;
reg a_z;               // NEW: a_q holds a zero activation
reg b_z;               // NEW: b_q holds a zero weight

wire [psum_bw-1:0] mac_out;
wire do_mac = inst_q[1] & ~a_z & ~b_z;   // NEW: only multiply when both operands are non-zero
// NEW: operand isolation. When the MAC is skipped, both multiplier inputs are forced to 0, so the
// product is 0 and the adder output equals c_q. During a run of skips nothing inside the MAC switches.
wire [bw-1:0] mul_a = do_mac ? a_q : {bw{1'b0}};
wire [bw-1:0] mul_b = do_mac ? b_q : {bw{1'b0}};

assign out_s   = drain ? c_q : {{(psum_bw-bw){b_q[bw-1]}}, b_q};
assign out_e   = a_q;
assign inst_e  = inst_q;
assign out_e_z = a_z;
assign out_s_z = b_z;

always @(posedge clk) begin
  if (reset) begin
    a_q <= 0; b_q <= 0; c_q <= 0; inst_q <= 0;
    a_z <= 1; b_z <= 1;
  end
  else if (drain == 0) begin
    a_z <= in_w_z;
    b_z <= in_n_z;
    if (!in_w_z) a_q <= in_w;            // zero: keep the old bits (no switching)
    if (!in_n_z) b_q <= in_n[bw-1:0];
    inst_q <= inst_w;
    if (do_mac) c_q <= mac_out;          // zero operand: skip, psum unchanged
  end
  else begin
    c_q <= in_n;                         // drain: shift psums down (unchanged from base OS)
  end
end

mac #(.bw(bw), .psum_bw(psum_bw)) mac_instance (
  .a(mul_a),
  .b(mul_b),
  .c(c_q),
  .out(mac_out)
);

`ifdef ACT_COUNT
// ---- Simulation-only activity counters (ACT_COUNT is defined only in core_tb.v; Quartus never sees this) ----
wire [bw-1:0] dbg_mul_a = mul_a;
wire [bw-1:0] dbg_mul_b = mul_b;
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
always @(posedge clk) if (!reset && !drain && do_mac) core_tb.mac_ops = core_tb.mac_ops + 1;   // psum updates
`endif

endmodule
