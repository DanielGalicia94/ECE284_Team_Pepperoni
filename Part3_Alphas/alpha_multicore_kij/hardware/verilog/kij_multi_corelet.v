`timescale 1ns / 1ps
/*
kij_multi_corelet: NK identical corelets driven in lock-step by one shared instruction.
The layer is the Part 1 layer (8 in x 8 out channels, 3x3 kernel). The 9 kernel positions (kij) are
split over the cores: in round r, core c holds the weights of kij = r*NK + c. All cores receive the same
activations; their L0/SRAM inputs come from multi_core, one slice per core.
Each core accumulates the psums of its own kij in its SFP. In the reduction cycle (inst[34] = red,
together with acc), core 0 adds the SFP outputs of all other cores; the other cores add 0.
inst[33:0] has the same encoding as corelet.v.
*/
module kij_multi_corelet (clk, reset, inst, l0_in, sfp_in, out, ofifo_valid, fifo_out);

parameter NK      = 3;          // number of cores (1, 3 or 9)
parameter col     = 8;
parameter row     = 8;
parameter bw      = 4;
parameter bw_psum = 2*bw+8;
localparam XW     = row*bw;        // activation/weight word per core
localparam PW     = col*bw_psum;   // psum word per core

input                clk;
input                reset;
input  [34:0]        inst;
input  [NK*XW-1:0]   l0_in;
input  [NK*PW-1:0]   sfp_in;       // from each core's psum SRAM
output [NK*PW-1:0]   out;          // each core's SFP output
output [NK*PW-1:0]   fifo_out;     // each core's OFIFO output
output               ofifo_valid;  // all OFIFOs valid

wire          red = inst[34];
wire [NK-1:0] valid_c;

assign ofifo_valid = &valid_c;

// sum of the SFP outputs of cores 1 .. NK-1, per output channel (16-bit lanes)
// slice c holds the sum over cores 1..c; slice NK-1 is what core 0 adds in the reduction cycle
wire [NK*PW-1:0] others;
assign others[0 +: PW] = {PW{1'b0}};

genvar c, k;
generate
  for (c = 1; c < NK; c = c + 1) begin : g_sum
    for (k = 0; k < col; k = k + 1) begin : g_lane
      assign others[c*PW + k*bw_psum +: bw_psum] = others[(c-1)*PW + k*bw_psum +: bw_psum]
                                                 + out[c*PW + k*bw_psum +: bw_psum];
    end
  end

  for (c = 0; c < NK; c = c + 1) begin : g_core
    wire [PW-1:0] sfp_in_c;
    if (c == 0) begin : g_root
      assign sfp_in_c = red ? others[(NK-1)*PW +: PW] : sfp_in[0 +: PW];
    end else begin : g_leaf
      assign sfp_in_c = red ? {PW{1'b0}} : sfp_in[c*PW +: PW];
    end

    corelet #(.bw(bw), .bw_psum(bw_psum), .col(col), .row(row)) corelet_inst (
      .clk        (clk),
      .reset      (reset),
      .inst       (inst[33:0]),
      .l0_in      (l0_in[c*XW +: XW]),
      .sfp_in     (sfp_in_c),
      .out        (out[c*PW +: PW]),
      .ofifo_valid(valid_c[c]),
      .fifo_out   (fifo_out[c*PW +: PW])
    );
  end
endgenerate

endmodule
