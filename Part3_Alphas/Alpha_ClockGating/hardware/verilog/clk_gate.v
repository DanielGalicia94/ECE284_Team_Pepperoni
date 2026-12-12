module clk_gate (clk, en, gclk);
  input  clk;
  input  en;
  output gclk;

  reg en_latch;
  always @(clk or en)
    if (!clk) en_latch = en;      // transparent while clk is low

  assign gclk = clk & en_latch;

`ifdef CG_STATS                   // simulation only: count delivered edges
  integer edges = 0;
  always @(posedge gclk) edges = edges + 1;
`endif
endmodule