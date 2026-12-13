// OPTIMIZATION 3: DOUBLE-BUFFERED PE. Same as the base OS mac_row plus the drain chain
// in_d / out_d (one 16-bit psum per column), which is separate from the weight path.
module mac_row (clk, out_s, in_w, in_n, valid, inst_w, reset, drain, in_d, out_d);

  parameter bw = 4;
  parameter psum_bw = 16;
  parameter col = 8;

  input  clk, reset;
  output [psum_bw*col-1:0] out_s;
  output [col-1:0] valid;
  input  [bw-1:0] in_w;
  input  [1:0] inst_w;             // inst[1]: execute, inst[0]: first step of a pass
  input  [psum_bw*col-1:0] in_n;
  input  drain;
  input  [psum_bw*col-1:0] in_d;   // NEW
  output [psum_bw*col-1:0] out_d;  // NEW

  wire [(col+1)*bw-1:0] temp;
  wire [(col+1)*2-1:0]  inst_temp;

  assign temp[bw-1:0]   = in_w;
  assign inst_temp[1:0] = inst_w;

  genvar i;
  generate
  for (i=1; i < col+1 ; i=i+1) begin : col_num
    mac_tile #(.bw(bw), .psum_bw(psum_bw)) mac_tile_instance (
      .clk(clk), .reset(reset), .drain(drain),
      .in_w  (temp[bw*i-1:bw*(i-1)]),
      .out_e (temp[bw*(i+1)-1:bw*i]),
      .inst_w(inst_temp[2*i-1:2*(i-1)]),
      .inst_e(inst_temp[2*i+1:2*i]),
      .in_n  (in_n[psum_bw*i-1:psum_bw*(i-1)]),
      .out_s (out_s[psum_bw*i-1:psum_bw*(i-1)]),
      .in_d  (in_d[psum_bw*i-1:psum_bw*(i-1)]),
      .out_d (out_d[psum_bw*i-1:psum_bw*(i-1)]));
    assign valid[i-1] = drain;
  end
  endgenerate

endmodule
