// Created by prof. Mingu Kang @VVIP Lab in UCSD ECE department
// Please do not spread this code without permission 
`timescale 1ns/1ps

module dual_core_tb;

parameter bw = 4;
parameter psum_bw = 16;
parameter len_kij = 9;
parameter len_onij = 8;   
parameter col = 8;
parameter row = 8;
parameter len_nij = 24;   
//parameters for psum write back. 512: Accumulation   1024: ReLU
parameter ACC_BASE  = 512;
parameter RELU_BASE = 1024;

reg clk = 0;
reg reset = 1;

wire [33:0] inst_q; 

reg [1:0]  inst_w_q = 0; 
reg [bw*row-1:0] D_xmem_q = 0;
reg CEN_xmem = 1;
reg WEN_xmem = 1;
reg [10:0] A_xmem = 0;
reg CEN_xmem_q = 1;
reg WEN_xmem_q = 1;
reg [10:0] A_xmem_q = 0;
reg CEN_pmem = 1;
reg WEN_pmem = 1;
reg [10:0] A_pmem = 0;
reg CEN_pmem_q = 1;
reg WEN_pmem_q = 1;
reg [10:0] A_pmem_q = 0;
reg ofifo_rd_q = 0;
reg relu_q = 0;
reg first_acc_q = 0;
reg l0_rd_q = 0;
reg l0_wr_q = 0;
reg execute_q = 0;
reg load_q = 0;
reg acc_q = 0;
reg acc = 0;
reg [bw*row-1:0] D_xmem1_q = 0;   

reg [1:0]  inst_w; 
reg [bw*row-1:0] D_xmem;
reg [psum_bw*col-1:0] answer;
reg [bw*row-1:0] D_xmem1;
reg [psum_bw*col-1:0] answer1;
reg [psum_bw*col-1:0] result0 [0:len_onij-1];  
reg [psum_bw*col-1:0] result1 [0:len_onij-1];


reg ofifo_rd;
reg relu;
reg first_acc;
reg l0_rd;
reg l0_wr;
reg execute;
reg load;
reg [8*30:1] stringvar;
reg [8*30:1] w_file_name;
wire ofifo_valid;
wire [col*psum_bw-1:0] sfp_out;
wire ofifo_valid1;
wire [col*psum_bw-1:0] sfp_out1;

integer x_file, x_scan_file ; // file_handler
integer w_file, w_scan_file ; // file_handler
integer acc_file, acc_scan_file ; // file_handler
integer out_file, out_scan_file ; // file_handler
integer captured_data; 
integer x_file1, out_file1, res_file;   
integer t, i, j, k, kij;
integer error;
integer cycle = 0;        
integer cyc_start, cyc_act, cyc_kij, cyc_acc;

assign inst_q[33] = acc_q;
assign inst_q[32] = CEN_pmem_q;
assign inst_q[31] = WEN_pmem_q;
assign inst_q[30:20] = A_pmem_q;
assign inst_q[19]   = CEN_xmem_q;
assign inst_q[18]   = WEN_xmem_q;
assign inst_q[17:7] = A_xmem_q;
assign inst_q[6]   = ofifo_rd_q;
assign inst_q[5]   = relu_q; //borrow for relu
assign inst_q[4]   = first_acc_q; //borrow for first accumulation
assign inst_q[3]   = l0_rd_q;
assign inst_q[2]   = l0_wr_q;
assign inst_q[1]   = execute_q; 
assign inst_q[0]   = load_q; 


dual_core  #(.bw(bw), .col(col), .row(row)) dual_core_instance (
	.clk(clk), 
	.inst(inst_q),
	.ofifo_valid0(ofifo_valid),
	.ofifo_valid1(ofifo_valid1),
    .D_xmem0(D_xmem_q), 
    .D_xmem1(D_xmem1_q), 
    .sfp_out0(sfp_out), 
    .sfp_out1(sfp_out1), 
	.reset(reset)); 


initial begin 

  inst_w   = 0; 
  D_xmem   = 0;
  D_xmem1  = 0;
  CEN_xmem = 1;
  WEN_xmem = 1;
  A_xmem   = 0;
  ofifo_rd = 0;
  relu = 0;
  first_acc = 0;
  l0_rd    = 0;
  l0_wr    = 0;
  execute  = 0;
  load     = 0;

  $dumpfile("dual_core_tb.vcd");
  $dumpvars(0,dual_core_tb);

  x_file = $fopen("activation_core0.txt", "r");
  acc_file = $fopen("acc_address_dual.txt", "r");   
  // Following three lines are to remove the first three comment lines of the file
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_scan_file = $fscanf(x_file,"%s", captured_data);
  x_file1 = $fopen("activation_core1.txt", "r");
  x_scan_file = $fscanf(x_file1,"%s", captured_data);
  x_scan_file = $fscanf(x_file1,"%s", captured_data);
  x_scan_file = $fscanf(x_file1,"%s", captured_data);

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
  cyc_start = cycle;

  /////// Activation data writing to memory ///////
  for (t=0; t<len_nij; t=t+1) begin  
    #0.5 clk = 1'b0;  x_scan_file = $fscanf(x_file,"%32b", D_xmem); x_scan_file = $fscanf(x_file1,"%32b", D_xmem1); WEN_xmem = 0; CEN_xmem = 0; if (t>0) A_xmem = A_xmem + 1;
    #0.5 clk = 1'b1;   
  end

  #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
  #0.5 clk = 1'b1; 

  $fclose(x_file);
  $fclose(x_file1);
  cyc_act = cycle;
  /////////////////////////////////////////////////


  for (kij=0; kij<9; kij=kij+1) begin  // kij loop

    case(kij)
     0: w_file_name = "weight_itile0_otile0_kij0.txt";
     1: w_file_name = "weight_itile0_otile0_kij1.txt";
     2: w_file_name = "weight_itile0_otile0_kij2.txt";
     3: w_file_name = "weight_itile0_otile0_kij3.txt";
     4: w_file_name = "weight_itile0_otile0_kij4.txt";
     5: w_file_name = "weight_itile0_otile0_kij5.txt";
     6: w_file_name = "weight_itile0_otile0_kij6.txt";
     7: w_file_name = "weight_itile0_otile0_kij7.txt";
     8: w_file_name = "weight_itile0_otile0_kij8.txt";
    endcase
    

    w_file = $fopen(w_file_name, "r");
    // Following three lines are to remove the first three comment lines of the file
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);
    w_scan_file = $fscanf(w_file,"%s", captured_data);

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





    /////// Kernel data writing to memory ///////

    A_xmem = 11'b10000000000;

    for (t=0; t<col; t=t+1) begin  
      #0.5 clk = 1'b0;  w_scan_file = $fscanf(w_file,"%32b", D_xmem); D_xmem1 = D_xmem; WEN_xmem = 0; CEN_xmem = 0; if (t>0) A_xmem = A_xmem + 1; 
      #0.5 clk = 1'b1;  
    end

    #0.5 clk = 1'b0;  WEN_xmem = 1;  CEN_xmem = 1; A_xmem = 0;
    #0.5 clk = 1'b1; 
    /////////////////////////////////////



    /////// Kernel data writing to L0 ///////
    A_xmem = 11'b10000000000; //write weight first
    
    for (t=0; t<col+1; t=t+1) begin
        #0.5 clk = 1'b0;
        if (t<col) begin CEN_xmem = 0; WEN_xmem = 1; if (t>0) A_xmem = A_xmem + 1; end
        else       begin CEN_xmem = 1; end
        if (t>0)   begin l0_wr = 1'b1; end
        #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0; l0_wr = 0; CEN_xmem = 1; A_xmem = 0;
    #0.5 clk = 1'b1;
    /////////////////////////////////////



    /////// Kernel loading to PEs ///////
    for (t=0; t<col; t=t+1) begin
        #0.5 clk = 1'b0; l0_rd = 1; load = 1;
        #0.5 clk = 1'b1;
    end
    /////////////////////////////////////
  


    ////// provide some intermission to clear up the kernel loading ///
    #0.5 clk = 1'b0;  load = 0; l0_rd = 0;
    #0.5 clk = 1'b1;  
  

    for (i=0; i<10 ; i=i+1) begin
      #0.5 clk = 1'b0;
      #0.5 clk = 1'b1;  
    end
    /////////////////////////////////////



    /////// Activation data writing to L0 ///////
    A_xmem = 11'b00000000000;
    
    for (t=0; t<len_nij+1; t=t+1) begin
        #0.5 clk = 1'b0;
        if (t<len_nij) begin CEN_xmem = 0; WEN_xmem = 1; if (t>0) A_xmem = A_xmem + 1; end
        else       begin CEN_xmem = 1; end
        if (t>0)   begin l0_wr = 1'b1; end
        #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0; l0_wr = 0; CEN_xmem = 1; A_xmem = 0;
    #0.5 clk = 1'b1;
    /////////////////////////////////////



    /////// Execution ///////
    for (t=0; t<len_nij; t=t+1) begin
        #0.5 clk = 1'b0; l0_rd = 1; execute = 1;
        #0.5 clk = 1'b1;
    end
    
        #0.5 clk = 1'b0; l0_rd = 0; execute = 0;
        #0.5 clk = 1'b1;
        
    for (i=0; i<row+col+2; i=i+1) begin
      #0.5 clk = 1'b0;
      #0.5 clk = 1'b1;
    end
    /////////////////////////////////////



    //////// OFIFO READ ////////
    // Ideally, OFIFO should be read while execution, but we have enough ofifo
    // depth so we can fetch out after execution.
    for (t=0; t<len_nij; t=t+1) begin
        #0.5 clk = 1'b0; ofifo_rd = 1; CEN_pmem = 0; WEN_pmem = 0; A_pmem = kij*len_nij + t;
        #0.5 clk = 1'b1;
    end
    #0.5 clk = 1'b0; ofifo_rd = 0; CEN_pmem = 1; WEN_pmem = 1; A_pmem = 0;
    #0.5 clk = 1'b1;
    /////////////////////////////////////


  end  // end of kij loop
  cyc_kij = cycle;


  ////////// Accumulation /////////
  out_file = $fopen("out_core0.txt", "r");  

  // Following three lines are to remove the first three comment lines of the file
  out_scan_file = $fscanf(out_file,"%s", answer); 
  out_scan_file = $fscanf(out_file,"%s", answer); 
  out_scan_file = $fscanf(out_file,"%s", answer); 
  out_file1 = $fopen("out_core1.txt", "r");
  out_scan_file = $fscanf(out_file1,"%s", answer1); 
  out_scan_file = $fscanf(out_file1,"%s", answer1); 
  out_scan_file = $fscanf(out_file1,"%s", answer1); 

  error = 0;



  $display("############ Verification Start during accumulation #############"); 

  for (i=0; i<len_onij+1; i=i+1) begin 

    #0.5 clk = 1'b0; 
    #0.5 clk = 1'b1; 

    if (i>0) begin
     out_scan_file = $fscanf(out_file,"%128b", answer); // reading from out file to answer
       if (sfp_out == answer)
         $display("%2d-th output featuremap Data matched! :D  (core0, overall pixel %0d)", i, i); 
       else begin
         $display("%2d-th output featuremap Data ERROR!! (core0, overall pixel %0d)", i, i); 
         $display("sfpout: %128b", sfp_out);
         $display("answer: %128b", answer);
         error = 1;
       end
     out_scan_file = $fscanf(out_file1,"%128b", answer1);
       if (sfp_out1 == answer1)
         $display("%2d-th output featuremap Data matched! :D  (core1, overall pixel %0d)", i, i+len_onij); 
       else begin
         $display("%2d-th output featuremap Data ERROR!! (core1, overall pixel %0d)", i, i+len_onij); 
         $display("sfpout1: %128b", sfp_out1);
         $display("answer1: %128b", answer1);
         error = 1;
       end
     result0[i-1] = sfp_out;
     result1[i-1] = sfp_out1;
    end
    
    if (i<len_onij) begin
        //Accumulation
        for (j=0; j<len_kij+1; j=j+1) begin 
            #0.5 clk = 1'b0;   
            if (j<len_kij) begin CEN_pmem = 0; WEN_pmem = 1; acc_scan_file = $fscanf(acc_file,"%11b", A_pmem); end
            else  begin CEN_pmem = 1; WEN_pmem = 1; end
    
            if (j>0)  acc = 1;
            if (j==1) first_acc = 1; else first_acc = 0;
            #0.5 clk = 1'b1;   
        end
        //write back to psum
        #0.5 clk = 1'b0; acc = 0; first_acc = 0; CEN_pmem = 0; WEN_pmem = 0; A_pmem = ACC_BASE + i;
        #0.5 clk = 1'b1; 
        //relu
        #0.5 clk = 1'b0; CEN_pmem = 1; WEN_pmem = 1; relu = 1;
        #0.5 clk = 1'b1; 
        //write back
        #0.5 clk = 1'b0; relu = 0; CEN_pmem = 0; WEN_pmem = 0; A_pmem = RELU_BASE + i;
        #0.5 clk = 1'b1; 
    
        #0.5 clk = 1'b0; CEN_pmem = 1; WEN_pmem = 1; A_pmem = 0;
        #0.5 clk = 1'b1; 
    end
  end  
    

  cyc_acc = cycle;
  $display("[dual] cycles: act->xmem %0d | 9 x kij (w load + L0 + exec + ofifo) %0d | acc+relu %0d | total %0d",
           cyc_act-cyc_start, cyc_kij-cyc_act, cyc_acc-cyc_kij, cyc_acc-cyc_start);

  if (error == 0) begin
  	$display("############ No error detected ##############"); 
  	$display("########### Project Completed !! ############"); 

  end

  $fclose(acc_file);

  res_file = $fopen("out_dual_result.txt", "w");
  $fwrite(res_file, "#time0col7[msb-lsb],time0col6[msb-lst],....,time0col0[lsb]\n");
  $fwrite(res_file, "#time1col7[msb-lsb],time1col6[msb-lst],....,time1col0[lsb]\n");
  $fwrite(res_file, "#................\n");
  for (t=0; t<len_onij; t=t+1) $fwrite(res_file, "%128b\n", result0[t]);
  for (t=0; t<len_onij; t=t+1) $fwrite(res_file, "%128b\n", result1[t]);
  $fclose(res_file);
  //////////////////////////////////

  for (t=0; t<10; t=t+1) begin  
    #0.5 clk = 1'b0;  
    #0.5 clk = 1'b1;  
  end

  #10 $finish;

end

always @ (posedge clk) cycle <= cycle + 1;   

always @ (posedge clk) begin
   inst_w_q   <= inst_w; 
   D_xmem_q   <= D_xmem;
   D_xmem1_q  <= D_xmem1;
   CEN_xmem_q <= CEN_xmem;
   WEN_xmem_q <= WEN_xmem;
   A_pmem_q   <= A_pmem;
   CEN_pmem_q <= CEN_pmem;
   WEN_pmem_q <= WEN_pmem;
   A_xmem_q   <= A_xmem;
   ofifo_rd_q <= ofifo_rd;
   acc_q      <= acc;
   relu_q <= relu;
   first_acc_q <= first_acc;
   l0_rd_q    <= l0_rd;
   l0_wr_q    <= l0_wr ;
   execute_q  <= execute;
   load_q     <= load;
end


endmodule




