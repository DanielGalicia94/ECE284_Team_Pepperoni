// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission
//
// OUTPUT-STATIONARY (OS) version of the course core_tb.v template.
// Reads the template data files by name: activation.txt, weight_kij0..8.txt, psum.txt.
// Run from the sim/ folder:  iveri filelist ; irun
// The testbench (acting as DRAM) rearranges them into OS order before writing the SRAMs.
//
// No channel tiling: 8 input channels and 8 output channels map directly onto the array.
// The 16 output pixels are done in 2 passes of 8 (array rows = output pixels), because each
// PE keeps one output: 16 pixels x 8 channels = 128 outputs, but the array has 64 PEs.
//
// inst[47:0]:
//   [47:37] A_wmem   [36] WEN_wmem  [35] CEN_wmem  [34] drain     [33] acc (unused in OS)
//   [32] CEN_pmem    [31] WEN_pmem  [30:20] A_pmem
//   [19] CEN_xmem    [18] WEN_xmem  [17:7] A_xmem
//   [6] ofifo_rd  [5] ififo_wr  [4] ififo_rd  [3] l0_rd  [2] l0_wr  [1] execute  [0] load (unused in OS)
`timescale 1ns/1ps
`define ACT_COUNT   // turns on the simulation-only activity counters in mac_tile.v

module core_tb;

parameter bw = 4;
parameter psum_bw = 16;
parameter len_kij = 9;
parameter len_onij = 16;
parameter col = 8;
parameter row = 8;
parameter len_nij = 36;
parameter len_ic = 8;                     // OS: input channels
parameter len_t = len_kij * len_ic;       // OS: 72 time steps per pass (t = kij*8 + ic)
parameter n_pass = len_onij / row;        // OS: 2 passes of 8 output pixels
parameter lead = 2;                       // OS: FIFO writes start this many cycles before reads

reg clk = 0;
reg reset = 1;

wire [47:0] inst_q;                       // OS: 48 bits (was 34)

reg [1:0]  inst_w_q = 0;
reg [bw*row-1:0] D_xmem_q = 0;
reg CEN_xmem = 1;
reg WEN_xmem = 1;
reg [10:0] A_xmem = 0;
reg CEN_xmem_q = 1;
reg WEN_xmem_q = 1;
reg [10:0] A_xmem_q = 0;
reg CEN_wmem = 1;                         // OS: weight SRAM controls
reg WEN_wmem = 1;
reg [10:0] A_wmem = 0;
reg CEN_wmem_q = 1;
reg WEN_wmem_q = 1;
reg [10:0] A_wmem_q = 0;
reg CEN_pmem = 1;
reg WEN_pmem = 1;
reg [10:0] A_pmem = 0;
reg CEN_pmem_q = 1;
reg WEN_pmem_q = 1;
reg [10:0] A_pmem_q = 0;
reg ofifo_rd_q = 0;
reg ififo_wr_q = 0;
reg ififo_rd_q = 0;
reg l0_rd_q = 0;
reg l0_wr_q = 0;
reg execute_q = 0;
reg load_q = 0;
reg acc_q = 0;
reg acc = 0;
reg drain_q = 0;                          // OS

reg [1:0]  inst_w;
reg [bw*row-1:0] D_xmem;
reg [psum_bw*col-1:0] answer;


reg ofifo_rd;
reg ififo_wr;
reg ififo_rd;
reg l0_rd;
reg l0_wr;
reg execute;
reg load;
reg drain;                                // OS
reg [8*30:1] stringvar;
reg [8*80:1] w_file_name;
reg [8*40:1] data_dir;   // optional: vvp compiled +data=<folder> reads the text files from <folder>
integer use_dir;
wire ofifo_valid;
wire [col*psum_bw-1:0] sfp_out;

integer x_file, x_scan_file ; // file_handler
integer w_file, w_scan_file ; // file_handler
integer acc_file, acc_scan_file ; // file_handler
integer out_file, out_scan_file ; // file_handler
integer captured_data;
integer t, i, j, k, kij;
integer error;

// OS: the "DRAM" copy of the WS-format files, and the OS-ordered words built from it
reg [bw*row-1:0] x_dram [0:len_nij-1];            // line nij = x[ic7..ic0]
reg [bw*row-1:0] w_dram [0:len_kij*col-1];        // line kij*8+oc = w[ic7..ic0]
reg [bw*row-1:0] w_os;                            // one weight word, OS order (cols 7..0)
reg [bw*row-1:0] x_os;                            // one activation word, OS order (rows 7..0)
reg [bw*row-1:0] file_word;                       // one line read from a file
integer pass, cyc, ic, oc, r, o, nij_in;

// OPTIMIZATION 2: structured-pruning controller
integer keep_ic [0:7];        // list of input channels that still have non-zero weights
integer n_keep;               // how many input channels are kept
integer len_te;               // time steps per pass after skipping = 9 * n_keep (was 72)
integer jj, nz;

// ---- measurement (simulation only) ----
integer tog_ab = 0, tog_c = 0, tog_mul = 0, tog_sum = 0, mac_ops = 0;          // filled in by mac_tile.v
integer cycle = 0, t_first = -1, t_last = -1;
integer xr = 0, xw = 0, wr_ = 0, ww = 0, pw = 0;      // SRAM reads / writes
always @(posedge clk) begin
  cycle = cycle + 1;
  if (t_first < 0 && !inst_q[19] && !inst_q[18]) t_first = cycle;    // first activation SRAM write
  if (!inst_q[32] && !inst_q[31]) t_last = cycle;                     // last psum SRAM store
  if (!core_instance.activation_SRAM.CEN) begin if (core_instance.activation_SRAM.WEN) xr = xr + 1; else xw = xw + 1; end
  if (!core_instance.weight_SRAM.CEN)     begin if (core_instance.weight_SRAM.WEN)     wr_ = wr_ + 1; else ww = ww + 1; end
  if (!core_instance.psum_SRAM.CEN && !core_instance.psum_SRAM.WEN) pw = pw + 1;
end

assign inst_q[47:37] = A_wmem_q;
assign inst_q[36] = WEN_wmem_q;
assign inst_q[35] = CEN_wmem_q;
assign inst_q[34] = drain_q;
assign inst_q[33] = acc_q;
assign inst_q[32] = CEN_pmem_q;
assign inst_q[31] = WEN_pmem_q;
assign inst_q[30:20] = A_pmem_q;
assign inst_q[19]   = CEN_xmem_q;
assign inst_q[18]   = WEN_xmem_q;
assign inst_q[17:7] = A_xmem_q;
assign inst_q[6]   = ofifo_rd_q;
assign inst_q[5]   = ififo_wr_q;
assign inst_q[4]   = ififo_rd_q;
assign inst_q[3]   = l0_rd_q;
assign inst_q[2]   = l0_wr_q;
assign inst_q[1]   = execute_q;
assign inst_q[0]   = load_q;


core  #(.bw(bw), .col(col), .row(row)) core_instance (
	.clk(clk),
	.inst(inst_q),
	.ofifo_valid(ofifo_valid),
        .D_xmem(D_xmem_q),
        .sfp_out(sfp_out),
	.reset(reset));


initial begin

  inst_w   = 0;
  D_xmem   = 0;
  CEN_xmem = 1;
  WEN_xmem = 1;
  A_xmem   = 0;
  CEN_wmem = 1;
  WEN_wmem = 1;
  A_wmem   = 0;
  CEN_pmem = 1;
  WEN_pmem = 1;
  A_pmem   = 0;
  ofifo_rd = 0;
  ififo_wr = 0;
  ififo_rd = 0;
  l0_rd    = 0;
  l0_wr    = 0;
  execute  = 0;
  load     = 0;
  acc      = 0;
  drain    = 0;
  error    = 0;

  $dumpfile("core_tb.vcd");
  $dumpvars(0,core_tb);

  use_dir = $value$plusargs("data=%s", data_dir);   // default: files in the current (sim) folder
  if (use_dir) $display("data folder: %0s", data_dir); else $display("data: text files in the current folder");
  if (use_dir) $sformat(w_file_name, "%0s/activation.txt", data_dir); else w_file_name = "activation.txt";
  x_file = $fopen(w_file_name, "r");
  // Following three lines are to remove the first three comment lines of the file
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_scan_file = $fscanf(x_file,"%s", captured_data);

  //////// Reset /////////
  #0.5 clk = 1'b0;   reset = 1;
  #0.5 clk = 1'b1;

  for (i=0; i<10 ; i=i+1) begin
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
  end

  #0.5 clk = 1'b0;   reset = 0;
  #0.5 clk = 1'b1;

  #0.5 clk = 1'b0;
  #0.5 clk = 1'b1;
  /////////////////////////


  /////// Read activation and kernel files (DRAM) ///////
  for (t=0; t<len_nij; t=t+1) begin
    x_scan_file = $fscanf(x_file,"%32b", file_word);
    x_dram[t] = file_word;
  end
  $fclose(x_file);

  for (kij=0; kij<9; kij=kij+1) begin  // kij loop

    if (use_dir) $sformat(w_file_name, "%0s/weight_kij%0d.txt", data_dir, kij); else $sformat(w_file_name, "weight_kij%0d.txt", kij);

    w_file = $fopen(w_file_name, "r");
    // Following three lines are to remove the first three comment lines of the file
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);

    for (t=0; t<col; t=t+1) begin
      w_scan_file = $fscanf(w_file,"%32b", file_word);
      w_dram[kij*col + t] = file_word;
    end
    $fclose(w_file);

  end  // end of kij loop
  /////////////////////////////////////////////////


  /////// OPTIMIZATION 2: find pruned input channels (the compiler / controller job) ///////
  // In OS the input channel is part of the TIME axis (t = kij*8 + ic). An input channel whose
  // weights are zero for every output channel and every kernel position adds nothing, so its
  // 9 time steps are simply never scheduled: no SRAM read, no FIFO write, no PE cycle.
  // (A pruned OUTPUT channel is a column of zero weights; the zero-skip PEs from optimization 1
  //  keep that whole column idle, but the column still exists, so it saves power, not cycles.)
  n_keep = 0;
  for (ic=0; ic<len_ic; ic=ic+1) begin
    nz = 0;
    for (t=0; t<len_kij*col; t=t+1)
      if (w_dram[t][bw*ic +: bw] != 0) nz = 1;
    if (nz) begin keep_ic[n_keep] = ic; n_keep = n_keep + 1; end
  end
  if (n_keep == 0) begin keep_ic[0] = 0; n_keep = 1; end      // all-zero layer: keep one channel
  len_te = len_kij * n_keep;
  $display("input channels kept: %0d of %0d -> %0d time steps per pass (was %0d)", n_keep, len_ic, len_te, len_t);
  for (oc=0; oc<col; oc=oc+1) begin
    nz = 0;
    for (kij=0; kij<len_kij; kij=kij+1) if (w_dram[kij*col + oc] != 0) nz = 1;
    if (!nz) $display("output channel %0d pruned: its column stays idle (zero-skip)", oc);
  end
  /////////////////////////////////////////////////


  /////// Activation data writing to memory (activation SRAM, OS order) ///////
  // word pass*72 + kij*8 + ic = x[ic][input pixel under output pixel o] for rows r = 7..0,
  // where o = pass*8 + r and the input pixel is (o/4 + kij/3)*6 + (o%4 + kij%3)
  A_xmem = 0;
  for (pass=0; pass<n_pass; pass=pass+1) begin
    for (kij=0; kij<len_kij; kij=kij+1) begin
      for (jj=0; jj<n_keep; jj=jj+1) begin       // OPT 2: kept input channels only
        ic = keep_ic[jj];
        for (r=0; r<row; r=r+1) begin
          o = pass*row + r;
          nij_in = (o/4 + kij/3)*6 + (o%4 + kij%3);
          x_os[bw*r +: bw] = x_dram[nij_in][bw*ic +: bw];
        end
        #0.5 clk = 1'b0;  D_xmem = x_os; WEN_xmem = 0; CEN_xmem = 0; A_xmem = pass*len_te + kij*n_keep + jj;
        #0.5 clk = 1'b1;
      end
    end
  end

  #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
  #0.5 clk = 1'b1;
  /////////////////////////////////////////////////


  /////// Kernel data writing to memory (weight SRAM, OS order) ///////
  // word kij*8 + ic = w[oc][ic][kij] for cols oc = 7..0
  for (kij=0; kij<len_kij; kij=kij+1) begin
    for (jj=0; jj<n_keep; jj=jj+1) begin         // OPT 2: kept input channels only
      ic = keep_ic[jj];
      for (oc=0; oc<col; oc=oc+1)
        w_os[bw*oc +: bw] = w_dram[kij*col + oc][bw*ic +: bw];
      #0.5 clk = 1'b0;  D_xmem = w_os; WEN_wmem = 0; CEN_wmem = 0; A_wmem = kij*n_keep + jj;
      #0.5 clk = 1'b1;
    end
  end

  #0.5 clk = 1'b0;  WEN_wmem = 1;  CEN_wmem = 1; A_wmem = 0;
  #0.5 clk = 1'b1;
  /////////////////////////////////////


  for (pass=0; pass<n_pass; pass=pass+1) begin  // pass loop: output pixels pass*8 .. pass*8+7

    /////// Kernel data writing to IFIFO + Activation data writing to L0 + Execution ///////
    // OS keeps no weights in the PEs, so there is no separate "kernel loading to PEs":
    // weights stream weight SRAM -> IFIFO -> top of the array while activations stream
    // activation SRAM -> L0 -> left of the array.
    // cycle cyc   : read activation SRAM [pass*72 + cyc] and weight SRAM [cyc]
    // cycle cyc+1 : SRAM data is valid -> write it into L0 and the IFIFO
    // from cyc = 1+lead : l0_rd, ififo_rd and execute rise in the SAME cycle, held 72 cycles
    for (cyc=0; cyc<=len_te+lead; cyc=cyc+1) begin     // OPT 2: len_te instead of 72
      #0.5 clk = 1'b0;
        CEN_xmem = 1; WEN_xmem = 1; CEN_wmem = 1; WEN_wmem = 1;
        l0_wr = 0; ififo_wr = 0; l0_rd = 0; ififo_rd = 0; execute = 0;
        if (cyc < len_te) begin
          CEN_xmem = 0; A_xmem = pass*len_te + cyc;
          CEN_wmem = 0; A_wmem = cyc;
        end
        if (cyc >= 1 && cyc <= len_te) begin
          l0_wr = 1; ififo_wr = 1;
        end
        if (cyc >= 1+lead) begin
          l0_rd = 1; ififo_rd = 1; execute = 1;
        end
      #0.5 clk = 1'b1;
    end

    #0.5 clk = 1'b0;  l0_rd = 0; ififo_rd = 0; execute = 0; CEN_xmem = 1; CEN_wmem = 1;
    #0.5 clk = 1'b1;
    /////////////////////////////////////


    ////// provide some intermission for the last products to reach PE(7,7) ///
    for (i=0; i<row+col+2 ; i=i+1) begin
      #0.5 clk = 1'b0;
      #0.5 clk = 1'b1;
    end
    /////////////////////////////////////


    /////// Drain: shift the finished outputs into the OFIFO ///////
    for (i=0; i<row ; i=i+1) begin
      #0.5 clk = 1'b0;  drain = 1;
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0;  drain = 0;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
    /////////////////////////////////////


    //////// OFIFO READ -> SFU (ReLU) -> psum SRAM ////////
    // the bottom row leaves first: vector k is output pixel pass*8 + 7 - k
    for (k=0; k<row ; k=k+1) begin
      #0.5 clk = 1'b0;  ofifo_rd = 1; CEN_pmem = 0; WEN_pmem = 0; A_pmem = pass*row + row-1 - k;
      #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0;  ofifo_rd = 0; CEN_pmem = 1; WEN_pmem = 1;
    #0.5 clk = 1'b1;
    /////////////////////////////////////

  end  // end of pass loop


  ////////// Accumulation /////////
  // OS: no accumulation in the SFU -- each PE already added all 72 products,
  // and ReLU was applied on the way from the OFIFO into psum SRAM.
  // Here the psum SRAM is read back and checked against out.txt.
  if (use_dir) $sformat(w_file_name, "%0s/psum.txt", data_dir); else w_file_name = "psum.txt";
  out_file = $fopen(w_file_name, "r");

  // Following three lines are to remove the first three comment lines of the file
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);
  out_scan_file = $fscanf(out_file,"%s", answer);

  $display("############ Verification Start #############");

  for (i=0; i<len_onij; i=i+1) begin

    #0.5 clk = 1'b0; CEN_pmem = 0; WEN_pmem = 1; A_pmem = i;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0; CEN_pmem = 1;
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;

    out_scan_file = $fscanf(out_file,"%128b", answer); // reading from out file to answer
    if (sfp_out == answer)
      $display("%2d-th output featuremap Data matched! :D", i);
    else begin
      $display("%2d-th output featuremap Data ERROR!!", i);
      $display("sfpout: %128b", sfp_out);
      $display("answer: %128b", answer);
      error = 1;
    end
  end


  if (error == 0) begin
  	$display("############ No error detected ##############");
  	$display("########### Project Completed !! ############");

  end

  $fclose(out_file);

  $display("############ Measurements ###################");
  $display("cycles (first SRAM write -> last psum store): %0d", t_last - t_first + 1);
  $display("PE psum updates (MACs done)                 : %0d", mac_ops);
  $display("PE a/b register bit toggles                 : %0d", tog_ab);
  $display("PE psum register bit toggles                : %0d", tog_c);
  $display("PE multiplier input bit toggles             : %0d", tog_mul);
  $display("PE adder output bit toggles                 : %0d", tog_sum);
  $display("activation SRAM writes / reads              : %0d / %0d", xw, xr);
  $display("weight SRAM writes / reads                  : %0d / %0d", ww, wr_);
  $display("psum SRAM writes                            : %0d", pw);
  //////////////////////////////////

  for (t=0; t<10; t=t+1) begin
    #0.5 clk = 1'b0;
    #0.5 clk = 1'b1;
  end

  #10 $finish;

end

always @ (posedge clk) begin
   inst_w_q   <= inst_w;
   D_xmem_q   <= D_xmem;
   CEN_xmem_q <= CEN_xmem;
   WEN_xmem_q <= WEN_xmem;
   A_pmem_q   <= A_pmem;
   CEN_pmem_q <= CEN_pmem;
   WEN_pmem_q <= WEN_pmem;
   A_xmem_q   <= A_xmem;
   CEN_wmem_q <= CEN_wmem;
   WEN_wmem_q <= WEN_wmem;
   A_wmem_q   <= A_wmem;
   ofifo_rd_q <= ofifo_rd;
   acc_q      <= acc;
   ififo_wr_q <= ififo_wr;
   ififo_rd_q <= ififo_rd;
   l0_rd_q    <= l0_rd;
   l0_wr_q    <= l0_wr ;
   execute_q  <= execute;
   load_q     <= load;
   drain_q    <= drain;
end


endmodule
