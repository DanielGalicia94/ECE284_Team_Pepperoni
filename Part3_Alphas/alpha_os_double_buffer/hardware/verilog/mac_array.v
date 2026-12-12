// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// OPTIMIZATION 3: DOUBLE-BUFFERED PE.
//  * weights always flow down (no longer forced to 0 while draining)
//  * a separate drain chain (top fed with 0) carries the shadow psums to the OFIFO
//  * out_s (to the OFIFO) is now the bottom of the drain chain
module mac_array (clk, reset, out_s, in_w, in_n, inst_w, valid, drain);

  parameter bw = 4;
  parameter psum_bw = 16;
  parameter col = 8;
  parameter row = 8;

  input  clk, reset;
  output [psum_bw*col-1:0] out_s;   // finished psums to the OFIFO
  input  [row*bw-1:0] in_w;
  input  [1:0] inst_w;              // inst[1]: execute, inst[0]: first step of a pass
  input  [bw*col-1:0] in_n;
  output [col-1:0] valid;
  input  drain;

  reg    [2*row-1:0] inst_w_temp;
  wire   [psum_bw*col*(row+1)-1:0] temp;     // weight path (sign-extended, as before)
  wire   [psum_bw*col*(row+1)-1:0] dtemp;    // NEW: drain path
  wire   [row*col-1:0] valid_temp;

  genvar i, j;

  assign out_s = dtemp[psum_bw*col*(row+1)-1:psum_bw*col*row];
  assign valid = valid_temp[row*col-1:row*col-col];
  assign dtemp[psum_bw*col-1:0] = {psum_bw*col{1'b0}};          // zeros enter the top of the drain chain

  generate
  for (j=1; j < col+1 ; j=j+1) begin : top_col
    assign temp[psum_bw*j-1 : psum_bw*(j-1)] =
        {{(psum_bw-bw){in_n[bw*j-1]}}, in_n[bw*j-1 : bw*(j-1)]};
  end
  endgenerate

  generate
  for (i=1; i < row+1 ; i=i+1) begin : row_num
    mac_row #(.bw(bw), .psum_bw(psum_bw), .col(col)) mac_row_instance (
      .clk(clk),
      .reset(reset),
      .in_w(in_w[bw*i-1:bw*(i-1)]),
      .inst_w(inst_w_temp[2*i-1:2*(i-1)]),
      .in_n(temp[psum_bw*col*i-1:psum_bw*col*(i-1)]),
      .valid(valid_temp[col*i-1:col*(i-1)]),
      .out_s(temp[psum_bw*col*(i+1)-1:psum_bw*col*(i)]),
      .drain(drain),
      .in_d(dtemp[psum_bw*col*i-1:psum_bw*col*(i-1)]),
      .out_d(dtemp[psum_bw*col*(i+1)-1:psum_bw*col*(i)]));
  end
  endgenerate

  always @ (posedge clk) begin
    if (reset)
      inst_w_temp <= 0;
    else begin
      inst_w_temp[1:0]   <= inst_w;
      inst_w_temp[3:2]   <= inst_w_temp[1:0];
      inst_w_temp[5:4]   <= inst_w_temp[3:2];
      inst_w_temp[7:6]   <= inst_w_temp[5:4];
      inst_w_temp[9:8]   <= inst_w_temp[7:6];
      inst_w_temp[11:10] <= inst_w_temp[9:8];
      inst_w_temp[13:12] <= inst_w_temp[11:10];
      inst_w_temp[15:14] <= inst_w_temp[13:12];
    end
  end

endmodule
