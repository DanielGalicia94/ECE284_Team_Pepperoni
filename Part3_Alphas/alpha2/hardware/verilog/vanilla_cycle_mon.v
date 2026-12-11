// Counts the cycles of the unmodified Part 1 core_tb.v with the same rule as kij_multi_core_tb.
`timescale 1ns/1ps

module vanilla_cycle_mon;

integer cycle = 0;
integer cyc_start = -1;
integer cyc_end = -1;

always @(posedge core_tb.clk) begin
  cycle = cycle + 1;
  // start: first activation write
  if (cyc_start < 0 && core_tb.CEN_xmem === 1'b0 && core_tb.WEN_xmem === 1'b0)
    cyc_start = cycle - 1;
  // end: one cycle after the last ReLU write
  if (cyc_end < 0 && core_tb.CEN_pmem === 1'b0 && core_tb.WEN_pmem === 1'b0 &&
      core_tb.A_pmem == core_tb.RELU_BASE + core_tb.len_onij - 1)
    cyc_end = cycle + 1;
  if (cycle == cyc_end)
    $display("VANILLA CYCLES total=%0d", cyc_end - cyc_start);
end

endmodule
