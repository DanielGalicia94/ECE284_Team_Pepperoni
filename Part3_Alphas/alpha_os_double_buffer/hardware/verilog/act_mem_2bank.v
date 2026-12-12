// OPTIMIZATION 3: TWO-BANK ACTIVATION MEMORY (Ch.9 p.3 "more banks", p.4 "double buffering")
// One single-port SRAM cannot be written (next pass's activations) and read (current pass)
// in the same cycle. Two banks can: address bit 10 picks the bank.
//   write port: wCEN, wA, D   (from the DRAM bus D_xmem)
//   read port : rCEN, rA, Q   (to L0)
// The controller must never write and read the SAME bank in the same cycle; if it does,
// the write wins and the read is dropped.
// Each bank holds 1024 words, so the total size is the same as the single 2048-word SRAM.
module act_mem_2bank (CLK, wCEN, wA, D, rCEN, rA, Q);

  input  CLK;
  input  wCEN;            // 0 = write this cycle
  input  [10:0] wA;
  input  [31:0] D;
  input  rCEN;            // 0 = read this cycle
  input  [10:0] rA;
  output [31:0] Q;

  wire w0 = !wCEN && (wA[10] == 1'b0);
  wire w1 = !wCEN && (wA[10] == 1'b1);
  wire r0 = !rCEN && (rA[10] == 1'b0);
  wire r1 = !rCEN && (rA[10] == 1'b1);
  wire [31:0] q0, q1;
  reg  rsel;

  sram_32b_w2048 #(.num(1024)) bank0 (.CLK(CLK), .D(D), .Q(q0),
      .CEN(!(w0 || r0)), .WEN(!w0), .A({1'b0, (w0 ? wA[9:0] : rA[9:0])}));
  sram_32b_w2048 #(.num(1024)) bank1 (.CLK(CLK), .D(D), .Q(q1),
      .CEN(!(w1 || r1)), .WEN(!w1), .A({1'b0, (w1 ? wA[9:0] : rA[9:0])}));

  always @(posedge CLK) if (!rCEN) rsel <= rA[10];   // remember which bank was read
  assign Q = rsel ? q1 : q0;

endmodule
