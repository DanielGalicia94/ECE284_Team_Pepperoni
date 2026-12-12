/*
Testbench for kij_multi_core: the Part 1 layer (8 in x 8 out channels, 3x3 conv on a 6x6 padded input)
with the 9 kernel positions split over NK cores (NK = 1, 3 or 9), all cores in lock-step.
1. The same 36 activation words are written to every core's SRAM (broadcast).
2. In round r (r = 0 .. 9/NK-1) core c runs the kij = r*NK + c pass: the same stages as core_tb.v
   (weights -> SRAM -> L0 -> PEs, activations -> L0, execute, OFIFO -> psum SRAM at r*36 + nij).
3. For every output pixel each core's SFP accumulates the psums of its own kij (one per round); the
   psum SRAM adds the per-core read offset in hardware, so the address below is shared by all cores.
   One reduction cycle then adds the partial sums of cores 1..NK-1 into core 0, followed by ReLU.
4. Core 0's pre- and post-ReLU results are compared with psum_pre_relu.txt and psum.txt.
Run it from ../sim. NK is set with iverilog -P kij_multi_core_tb.NK=..., +NO_VCD skips the waveform.
*/
`timescale 1ns/1ps

module kij_multi_core_tb;

parameter NK = 3;                 // number of cores (1, 3 or 9)

parameter bw       = 4;
parameter psum_bw  = 16;
parameter col      = 8;
parameter row      = 8;
parameter len_kij  = 9;
parameter len_onij = 16;
parameter len_nij  = 36;
parameter ACC_BASE  = 512;
parameter RELU_BASE = 1024;

localparam XW = row*bw;
localparam PW = col*psum_bw;
localparam NR = len_kij/NK;       // rounds (kij passes per core)

reg clk = 0;
reg reset = 1;

wire [34:0] inst_q;

reg [NK*XW-1:0] D_xmem_q = 0;
reg CEN_xmem = 1, WEN_xmem = 1;
reg [10:0] A_xmem = 0;
reg CEN_xmem_q = 1, WEN_xmem_q = 1;
reg [10:0] A_xmem_q = 0;
reg CEN_pmem = 1, WEN_pmem = 1;
reg [10:0] A_pmem = 0;
reg CEN_pmem_q = 1, WEN_pmem_q = 1;
reg [10:0] A_pmem_q = 0;
reg ofifo_rd_q = 0, relu_q = 0, first_acc_q = 0, l0_rd_q = 0, l0_wr_q = 0;
reg execute_q = 0, load_q = 0, acc_q = 0, red_q = 0;

reg [NK*XW-1:0] D_xmem;
reg ofifo_rd, relu, first_acc, l0_rd, l0_wr, execute, load, acc, red;

wire ofifo_valid;
wire [NK*PW-1:0] sfp_out;

assign inst_q[34]    = red_q;
assign inst_q[33]    = acc_q;
assign inst_q[32]    = CEN_pmem_q;
assign inst_q[31]    = WEN_pmem_q;
assign inst_q[30:20] = A_pmem_q;
assign inst_q[19]    = CEN_xmem_q;
assign inst_q[18]    = WEN_xmem_q;
assign inst_q[17:7]  = A_xmem_q;
assign inst_q[6]     = ofifo_rd_q;
assign inst_q[5]     = relu_q;
assign inst_q[4]     = first_acc_q;
assign inst_q[3]     = l0_rd_q;
assign inst_q[2]     = l0_wr_q;
assign inst_q[1]     = execute_q;
assign inst_q[0]     = load_q;

kij_multi_core #(.NK(NK), .bw(bw), .col(col), .row(row)) dut (
  .clk(clk), .inst(inst_q), .ofifo_valid(ofifo_valid),
  .D_xmem(D_xmem_q), .sfp_out(sfp_out), .reset(reset));

// stimulus and golden data
reg [XW-1:0] act_mem [0:len_nij-1];             // [nij]
reg [XW-1:0] w_mem   [0:len_kij*col-1];         // [kij*8 + oc]
reg [PW-1:0] out_mem [0:len_onij-1];            // post-ReLU, [o]
reg [PW-1:0] pre_mem [0:len_onij-1];            // pre-ReLU,  [o]

integer fd, r, t, k, i, j, c, o, rr, kij0;
integer error, checks;
reg [8*80:1] fname;
reg [8*80:1] token;
reg [XW-1:0] rd32;
reg [PW-1:0] rd128;

task skip_header(input integer f);
  integer h;
  begin
    for (h = 0; h < 3; h = h + 1) r = $fscanf(f, "%s", token);
  end
endtask

task open_file(input [8*80:1] name);
  begin
    fd = $fopen(name, "r");
    if (fd == 0) begin $display("ERROR: cannot open %0s", name); $finish; end
    skip_header(fd);
  end
endtask

task load_files;
  begin
    open_file("activation.txt");
    for (i = 0; i < len_nij; i = i + 1) begin r = $fscanf(fd, "%32b", rd32); act_mem[i] = rd32; end
    $fclose(fd);
    for (k = 0; k < len_kij; k = k + 1) begin
      $sformat(fname, "weight_kij%0d.txt", k);
      open_file(fname);
      for (i = 0; i < col; i = i + 1) begin r = $fscanf(fd, "%32b", rd32); w_mem[k*col + i] = rd32; end
      $fclose(fd);
    end
    open_file("psum.txt");
    for (i = 0; i < len_onij; i = i + 1) begin r = $fscanf(fd, "%128b", rd128); out_mem[i] = rd128; end
    $fclose(fd);
    open_file("psum_pre_relu.txt");
    for (i = 0; i < len_onij; i = i + 1) begin r = $fscanf(fd, "%128b", rd128); pre_mem[i] = rd128; end
    $fclose(fd);
  end
endtask

// one full clock (signals set before this call are latched on its posedge)
task tick;
  begin
    #0.5 clk = 1'b1;
    #0.5 clk = 1'b0;
  end
endtask

task do_reset;
  begin
    reset = 1;
    for (i = 0; i < 11; i = i + 1) tick;
    reset = 0;
    tick;
    tick;
  end
endtask

// compare the SFP output of core 0 (which holds the reduced result) with the expected file
task check_out(input integer onij, input integer pre);
  reg [PW-1:0] got, exp;
  begin
    got = sfp_out[0 +: PW];
    exp = pre ? pre_mem[onij] : out_mem[onij];
    checks = checks + 1;
    if (got !== exp) begin
      error = error + 1;
      $display("ERROR onij %2d (%0s): got %h exp %h", onij, pre ? "pre-ReLU" : "post-ReLU", got, exp);
    end
  end
endtask

// cycle counters
integer cycle = 0;
integer cyc_start, cyc_compute_end, cyc_end;
always @(posedge clk) cycle <= cycle + 1;

// main sequence
initial begin
  D_xmem = 0; ofifo_rd = 0; relu = 0; first_acc = 0; l0_rd = 0; l0_wr = 0;
  execute = 0; load = 0; acc = 0; red = 0;
  error = 0; checks = 0;

  if (NK != 1 && NK != 3 && NK != 9) begin
    $display("ERROR: NK=%0d, only 1, 3 or 9 cores are supported", NK);
    $finish;
  end
  if (!$test$plusargs("NO_VCD")) begin
    $dumpfile("kij_multi_core_tb.vcd");
    $dumpvars(0, kij_multi_core_tb);
  end

  load_files;
  $display("kij_multi_core_tb: NK=%0d cores, %0d kij rounds per core", NK, NR);

  #0.5 clk = 1'b0;
  do_reset;
  cyc_start = cycle;

  // activations -> SRAM of every core (same data, addr 0..35)
  for (t = 0; t < len_nij; t = t + 1) begin
    for (c = 0; c < NK; c = c + 1) D_xmem[c*XW +: XW] = act_mem[t];
    WEN_xmem = 0; CEN_xmem = 0; A_xmem = t;
    tick;
  end
  WEN_xmem = 1; CEN_xmem = 1; A_xmem = 0;
  tick;

  for (rr = 0; rr < NR; rr = rr + 1) begin
    do_reset;

    // weights -> SRAM (addr 1024+): core c gets kij = rr*NK + c
    for (t = 0; t < col; t = t + 1) begin
      for (c = 0; c < NK; c = c + 1) D_xmem[c*XW +: XW] = w_mem[(rr*NK + c)*col + t];
      WEN_xmem = 0; CEN_xmem = 0; A_xmem = 11'd1024 + t;
      tick;
    end
    WEN_xmem = 1; CEN_xmem = 1; A_xmem = 0;
    tick;

    // weights SRAM -> L0
    for (t = 0; t < col+1; t = t + 1) begin
      if (t < col) begin CEN_xmem = 0; WEN_xmem = 1; A_xmem = 11'd1024 + t; end
      else               CEN_xmem = 1;
      if (t > 0) l0_wr = 1;
      tick;
    end
    l0_wr = 0; CEN_xmem = 1; A_xmem = 0;
    tick;

    // L0 -> PE weight registers
    for (t = 0; t < col; t = t + 1) begin
      l0_rd = 1; load = 1;
      tick;
    end
    load = 0; l0_rd = 0;
    tick;
    for (i = 0; i < 10; i = i + 1) tick;

    // activations SRAM -> L0
    for (t = 0; t < len_nij+1; t = t + 1) begin
      if (t < len_nij) begin CEN_xmem = 0; WEN_xmem = 1; A_xmem = t; end
      else                     CEN_xmem = 1;
      if (t > 0) l0_wr = 1;
      tick;
    end
    l0_wr = 0; CEN_xmem = 1; A_xmem = 0;
    tick;

    // execute
    for (t = 0; t < len_nij; t = t + 1) begin
      l0_rd = 1; execute = 1;
      tick;
    end
    l0_rd = 0; execute = 0;
    tick;
    for (i = 0; i < row+col+2; i = i + 1) tick;

    // OFIFO -> psum SRAM (shared address rr*36 + nij)
    for (t = 0; t < len_nij; t = t + 1) begin
      ofifo_rd = 1; CEN_pmem = 0; WEN_pmem = 0; A_pmem = rr*len_nij + t;
      tick;
    end
    ofifo_rd = 0; CEN_pmem = 1; WEN_pmem = 1; A_pmem = 0;
    tick;
  end
  cyc_compute_end = cycle;

  // accumulation (one psum per round in every core) + reduction + ReLU
  for (o = 0; o < len_onij; o = o + 1) begin
    for (j = 0; j < NR+1; j = j + 1) begin
      if (j < NR) begin
        kij0 = j*NK;                           // kij of core 0 in round j; core c adds its offset in hardware
        CEN_pmem = 0; WEN_pmem = 1;
        A_pmem = j*len_nij + ((o/4) + (kij0/3))*6 + ((o%4) + (kij0%3));
      end else begin
        CEN_pmem = 1; WEN_pmem = 1;
      end
      acc       = (j > 0);
      first_acc = (j == 1);
      tick;
    end
    acc = 0; first_acc = 0;
    if (NK > 1) begin                          // cross-core reduction cycle
      acc = 1; red = 1;
      tick;
      acc = 0; red = 0;
    end
    // write accumulated (pre-ReLU) result
    CEN_pmem = 0; WEN_pmem = 0; A_pmem = ACC_BASE + o;
    tick;
    check_out(o, 1);
    // ReLU
    CEN_pmem = 1; WEN_pmem = 1; relu = 1;
    tick;
    // write ReLU result
    relu = 0; CEN_pmem = 0; WEN_pmem = 0; A_pmem = RELU_BASE + o;
    tick;
    CEN_pmem = 1; WEN_pmem = 1; A_pmem = 0;
    tick;
    check_out(o, 0);
  end
  cyc_end = cycle;

  $display("------------------------------------------------------------");
  $display("CONFIG NK=%0d cores  checks=%0d errors=%0d", NK, checks, error);
  $display("CYCLES total=%0d  (compute=%0d)", cyc_end - cyc_start, cyc_compute_end - cyc_start);
  if (error == 0) $display("############ No error detected ##############");
  else            $display("############ %0d errors ##############", error);
  $display("------------------------------------------------------------");

  for (t = 0; t < 10; t = t + 1) tick;
  $finish;
end

// register all controls/data once more (same convention as core_tb.v)
always @(posedge clk) begin
  D_xmem_q    <= D_xmem;
  CEN_xmem_q  <= CEN_xmem;
  WEN_xmem_q  <= WEN_xmem;
  A_xmem_q    <= A_xmem;
  CEN_pmem_q  <= CEN_pmem;
  WEN_pmem_q  <= WEN_pmem;
  A_pmem_q    <= A_pmem;
  ofifo_rd_q  <= ofifo_rd;
  acc_q       <= acc;
  red_q       <= red;
  relu_q      <= relu;
  first_acc_q <= first_acc;
  l0_rd_q     <= l0_rd;
  l0_wr_q     <= l0_wr;
  execute_q   <= execute;
  load_q      <= load;
end

endmodule
