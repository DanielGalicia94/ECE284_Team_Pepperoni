// OPTIMIZATION 3: core with the two-bank activation memory.
// inst is widened from 48 to 60 bits to add a separate activation READ port:
//   [59] CEN_xrd (0 = read activation memory)   [58:48] A_xrd (read address, bit 10 = bank)
//   [47:0] unchanged; inst[19:7] (CEN/WEN/A_xmem) is now the activation WRITE port only
//   inst[0] = "first step of a pass" for the double-buffered PEs
module core(clk, reset, D_xmem, inst, sfp_out, ofifo_valid);

parameter bw = 4;
parameter psum_bw = 16;
parameter row = 8;
parameter col = 8;

input clk;
input reset;
input [bw*row-1:0] D_xmem;
input [59:0] inst;
output [psum_bw*col-1:0] sfp_out;
output ofifo_valid;

wire [bw*row-1:0] xmem_out;
wire [bw*col-1:0] wmem_out;
wire [psum_bw*col-1:0] corelet_out;

// write port: CEN = inst[19] and WEN = inst[18] both low; read port: inst[59] low
act_mem_2bank activation_SRAM (.CLK(clk), .wCEN(inst[19] | inst[18]), .wA(inst[17:7]), .D(D_xmem),
                               .rCEN(inst[59]), .rA(inst[58:48]), .Q(xmem_out));

sram_32b_w2048 weight_SRAM(.CLK(clk), .WEN(inst[36]), .CEN(inst[35]), .D(D_xmem), .A(inst[47:37]), .Q(wmem_out));

corelet #(.bw(bw), .psum_bw(psum_bw), .row(row), .col(col)) corelet_inst (.clk(clk), .reset(reset), .inst(inst[34:0]), .l0_in(xmem_out), .w_in(wmem_out), .out(corelet_out), .ofifo_valid(ofifo_valid));

sram_128b_w2048 psum_SRAM(.CLK(clk), .WEN(inst[31]), .CEN(inst[32]), .D(corelet_out), .A(inst[30:20]), .Q(sfp_out));

endmodule
