// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// OPTIMIZATION 1: ZERO-SKIP. Same as the base OS mac_array, plus the guard bits:
//   * a zero detector on each row's activation input (left edge)
//   * a zero detector on each column's weight input (top edge)
//   * the weight zero flags travel down the columns with the weights
module mac_array (clk, reset, out_s, in_w, in_n, inst_w, valid, drain);

  parameter bw = 4;
  parameter psum_bw = 16;
  parameter col = 8;
  parameter row = 8;

  input  clk, reset;
  output [psum_bw*col-1:0] out_s;
  input  [row*bw-1:0] in_w;
  input  [1:0] inst_w;              // inst[1]: execute
  input  [bw*col-1:0] in_n;
  output [col-1:0] valid;
  input  drain;

  reg    [2*row-1:0] inst_w_temp;
  wire   [psum_bw*col*(row+1)-1:0] temp;
  wire   [row*col-1:0] valid_temp;
  wire   [col*(row+1)-1:0] nz_temp;   // NEW: weight zero flags, one per column per row boundary
  wire   [row-1:0] wz;                // NEW: activation zero flag per row

  genvar i, j;

  assign out_s = temp[psum_bw*col*(row+1)-1:psum_bw*col*row];
  assign valid = valid_temp[row*col-1:row*col-col];

  generate
  for (j=1; j < col+1 ; j=j+1) begin : top_col
    assign temp[psum_bw*j-1 : psum_bw*(j-1)] =
        drain ? {psum_bw{1'b0}}
              : {{(psum_bw-bw){in_n[bw*j-1]}}, in_n[bw*j-1 : bw*(j-1)]};
    assign nz_temp[j-1] = (in_n[bw*j-1 : bw*(j-1)] == 0);      // NEW: weight guard bit
  end
  endgenerate

  generate
  for (i=1; i < row+1 ; i=i+1) begin : row_num
    assign wz[i-1] = (in_w[bw*i-1:bw*(i-1)] == 0);              // NEW: activation guard bit
    mac_row #(.bw(bw), .psum_bw(psum_bw), .col(col)) mac_row_instance (
      .clk(clk),
      .reset(reset),
      .in_w(in_w[bw*i-1:bw*(i-1)]),
      .inst_w(inst_w_temp[2*i-1:2*(i-1)]),
      .in_n(temp[psum_bw*col*i-1:psum_bw*col*(i-1)]),
      .valid(valid_temp[col*i-1:col*(i-1)]),
      .out_s(temp[psum_bw*col*(i+1)-1:psum_bw*col*(i)]),
      .drain(drain),
      .in_w_z(wz[i-1]),
      .in_n_z(nz_temp[col*i-1:col*(i-1)]),
      .out_s_z(nz_temp[col*(i+1)-1:col*i]));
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
