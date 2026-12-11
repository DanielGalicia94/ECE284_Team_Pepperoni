// OPTIMIZATION 4: ZERO-WORD COMPRESSION WITH GUARD BITS (Ch.10 p.3, Ch.9 pp. 22-24)
// Wraps a 32-bit SRAM. Same ports as sram_32b_w2048 (plus reset), so core.v barely changes.
//
// WRITE (CEN=0, WEN=0, logical address A):
//   guard[A] <= (D == 0)
//   only a NON-zero word is stored, packed at the next free physical address (wptr)
//   -> all-zero words cost 1 guard bit instead of a 32-bit SRAM word and an SRAM write
// READ  (CEN=0, WEN=1, logical address A):
//   if guard[A] = 1 the SRAM is NOT enabled (bank gated) and Q returns 0 next cycle
//   otherwise the SRAM reads the next packed word (rptr) and Q returns it
//
// Packing means logical words must be written in increasing address order, and read as a
// stream in the same order. That is exactly how OS uses these memories: each pass streams
// consecutive words. A read of logical address 0 restarts the read pointer at the start
// (the weight SRAM is streamed once per pass).
module zero_gated_sram (CLK, reset, D, Q, CEN, WEN, A);

  parameter depth = 256;            // number of guard bits = logical words this layer needs
  parameter abits = 8;              // log2(depth)

  input  CLK;
  input  reset;
  input  CEN;
  input  WEN;
  input  [31:0] D;
  input  [10:0] A;
  output [31:0] Q;

  reg  guard [0:depth-1];           // 1 = this logical word is all zero
  reg  [10:0] wptr;                 // next free physical address
  reg  [10:0] rptr;                 // next packed word to read
  reg  zero_q;                      // the word being returned this cycle is a zero word

  wire wr      = !CEN && !WEN;
  wire rd      = !CEN &&  WEN;
  wire d_zero  = (D == 32'b0);
  wire g       = guard[A[abits-1:0]];
  wire [10:0] wbase = (A == 11'd0) ? 11'd0 : wptr;   // writing address 0 restarts packing
  wire [10:0] rbase = (A == 11'd0) ? 11'd0 : rptr;   // reading address 0 restarts the stream
  wire wr_phys = wr && !d_zero;
  wire rd_phys = rd && !g;
  wire [31:0] q_phys;

  sram_32b_w2048 mem (.CLK(CLK), .D(D), .Q(q_phys),
                      .CEN(!(wr_phys || rd_phys)),    // gated: no access for a zero word
                      .WEN(!wr_phys),
                      .A(wr_phys ? wbase : rbase));

  always @(posedge CLK) begin
    if (reset) begin
      wptr <= 0; rptr <= 0; zero_q <= 1'b1;
    end
    else begin
      if (wr) begin
        guard[A[abits-1:0]] <= d_zero;
        wptr <= wbase + (d_zero ? 11'd0 : 11'd1);
      end
      if (rd) begin
        zero_q <= g;
        rptr   <= rbase + (g ? 11'd0 : 11'd1);
      end
    end
  end

  assign Q = zero_q ? 32'b0 : q_phys;

endmodule
