`timescale 1ns / 1ps
/*
kij_multi_core: kij_multi_corelet plus one activation/weight SRAM and one psum SRAM per core.
All SRAMs use the same address and control fields of the instruction; only the data differ per core.
D_xmem[c*32 +: 32] and sfp_out[c*128 +: 128] belong to core c, inst[34] is the cross-core reduction.

psum read offset: in round r, core c holds kij = r*NK + c. For NK = 3 that is ky = r (same for all
cores) and kx = c, for NK = 9 it is ky = c/3 and kx = c%3. The psum that output pixel (oy, ox) needs from
kij sits at r*36 + (oy+ky)*6 + (ox+kx), so core c reads at the shared address plus OFF = (c/3)*6 + c%3.
The offset is applied to psum SRAM reads only (WEN = 1); writes use the shared address.
*/
module kij_multi_core (clk, D_xmem, sfp_out, inst, reset, ofifo_valid);

parameter NK      = 3;          // number of cores (1, 3 or 9)
parameter col     = 8;
parameter row     = 8;
parameter bw      = 4;
parameter bw_psum = 2*bw+8;
localparam XW     = row*bw;
localparam PW     = col*bw_psum;

input               clk;
input               reset;
input  [34:0]       inst;
input  [NK*XW-1:0]  D_xmem;
output [NK*PW-1:0]  sfp_out;
output              ofifo_valid;

wire [NK*XW-1:0] xmem_out;
wire [NK*PW-1:0] pmem_out;
wire [NK*PW-1:0] corelet_out;
wire [NK*PW-1:0] fifo_out;

// shared SRAM control (same fields as core.v)
wire        xmem_CEN = inst[19];
wire        xmem_WEN = inst[18];
wire [10:0] xmem_add = inst[17:7];
wire        pmem_CEN = inst[32];
wire        pmem_WEN = inst[31];
wire [10:0] pmem_add = inst[30:20];

assign sfp_out = corelet_out;

genvar c;
generate
  for (c = 0; c < NK; c = c + 1) begin : g_core
    localparam [10:0] OFF = (c/3)*6 + (c%3);
    wire [PW-1:0] pmem_in  = inst[6] ? fifo_out[c*PW +: PW] : corelet_out[c*PW +: PW];
    wire [10:0]   pmem_a_c = pmem_WEN ? pmem_add + OFF : pmem_add;

    sram_32b_w2048 xmem_inst (
      .CLK(clk), .D(D_xmem[c*XW +: XW]), .Q(xmem_out[c*XW +: XW]),
      .CEN(xmem_CEN), .WEN(xmem_WEN), .A(xmem_add));

    sram_128b_w2048 pmem_inst (
      .CLK(clk), .D(pmem_in), .Q(pmem_out[c*PW +: PW]),
      .CEN(pmem_CEN), .WEN(pmem_WEN), .A(pmem_a_c));
  end
endgenerate

kij_multi_corelet #(.NK(NK), .bw(bw), .bw_psum(bw_psum), .col(col), .row(row)) kij_multi_corelet_inst (
  .clk        (clk),
  .reset      (reset),
  .inst       (inst),
  .l0_in      (xmem_out),
  .sfp_in     (pmem_out),
  .out        (corelet_out),
  .ofifo_valid(ofifo_valid),
  .fifo_out   (fifo_out)
);

endmodule
