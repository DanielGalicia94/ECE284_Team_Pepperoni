module dual_core (clk, D_xmem0, D_xmem1, sfp_out0, sfp_out1, inst, reset, ofifo_valid0, ofifo_valid1);

parameter col = 8;
parameter row = 8;
parameter bw = 4;
parameter bw_psum = 2*bw+8;

input  clk;
input  reset;
input  [33:0] inst;
input  [row*bw-1:0] D_xmem0;
input  [row*bw-1:0] D_xmem1;
output [bw_psum*col-1:0] sfp_out0;
output [bw_psum*col-1:0] sfp_out1;
output ofifo_valid0;
output ofifo_valid1;

core #(.bw(bw), .bw_psum(bw_psum), .col(col), .row(row)) core0_instance (
        .clk(clk),
        .inst(inst),
        .ofifo_valid(ofifo_valid0),
        .D_xmem(D_xmem0),
        .sfp_out(sfp_out0),
        .reset(reset)
);

core #(.bw(bw), .bw_psum(bw_psum), .col(col), .row(row)) core1_instance (
        .clk(clk),
        .inst(inst),
        .ofifo_valid(ofifo_valid1),
        .D_xmem(D_xmem1),
        .sfp_out(sfp_out1),
        .reset(reset)
);

endmodule
