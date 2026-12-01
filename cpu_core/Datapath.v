`timescale 1ns / 1ps
module Datapath (
    input clk, rst,
    input cpu_en, irq,
    input [31:0] instrD,
    input [31:0] DM_data_oM,
    input reg_write_enE, reg_write_enM,
    input reg_write_enW, alu_src_muxE,
    input [1:0] reg_dst_muxE,
    input [1:0] reg_data_muxE, reg_data_muxM, reg_data_muxW,
    input branchE, jumpE,
    input used_rsD, used_rtD,
    input imm_zero_extD, branch_neE,
    input [3:0] alu_controlE,
    input jrE, cp0_write_enE, eretD, eretE,
    input bus_wait,
    output [31:0] pc_oF, early_resultM, DM_data_iM,
    output hold_de, hold_em, hold_fd, validM,
    output bubble_e, bubble_w,
    output validW, stall
);

    // F阶段变量
    wire [31:0] pc_plus4F;
    
    // D阶段变量
    wire [4:0] rsD, rtD, rdD, shamtD;
    wire [15:0] lw_offsetD;
    wire [31:0] pc_plus4D, pc_branchD, pc_jumpD;
    wire [31:0] imm_extD, imm_ext_sl2D, jump_sl2D;
    wire [31:0] RF_data_o1D, RF_data_o2D;

    // E阶段变量
    wire zeroE, branch_selE, jump_selE, jr_selE, eret_selE;
    wire [31:0] pc_branchE, pc_jumpE, pc_jrE, pc_iE;
    wire [4:0] RF_address3E, rsE, rtE, rdE, shamtE;
    wire [31:0] imm_extE, pc_plus4E;
    wire [31:0] DM_data_iE, alu_src_i2E, alu_resultE;
    wire [31:0] RF_data_o1E, RF_data_o2E;
    wire [31:0] cp0_rdataE, early_resultE;
    wire cp0_weE;

    // M阶段变量
    wire [4:0] RF_address3M;
    wire [31:0] early_resultM;

    // W阶段变量
    wire RF_data_srcW;
    wire [4:0] RF_address3W;
    wire [31:0] early_resultW;
    wire [31:0] DM_data_oW;
    wire [31:0] RF_data_iW;

    // HAZARD 变量
    wire redirectE;
    wire [31:0] ForwardValueM, ForwardValueW;

    // Valid_pipeline 变量
    wire validD, validE, validM;
    wire [3:0] valid_signs;
    wire rf_write_enW;

    // 前递E变量
    wire [31:0] alu_src_i1E, alu_src_i0E;
    wire [1:0] forwardAE, forwardBE;

    // 中断处理变量
    wire status_ie, status_exl;
    wire interrupt_acceptD, eret_fireE;
    wire cp0_write_fireE;
    wire [2:0] pc_src_selE;
    wire [31:0] pc_eretE;
    wire [31:0] cp0_status;

    // 流水线暂停变量
    wire  hold_pc, hold_front;

    assign rsD = instrD[25:21];
    assign rtD = instrD[20:16];
    assign rdD = instrD[15:11];
    assign shamtD = instrD[10:6];
    assign lw_offsetD = instrD[15:0];

    assign DM_data_iE = alu_src_i0E;


    // =======中断处理 && pc_src=======
    assign status_ie = cp0_status[0];
    assign status_exl = cp0_status[1];
    assign cp0_write_fireE = validE && cp0_write_enE;
    assign interrupt_acceptD = irq && status_ie && !status_exl && validD && !cp0_write_fireE && !redirectE && !hold_front;
    
    assign eret_fireE = cpu_en && validE && eretE && !hold_front; 
    assign eret_selE = eret_fireE;

    // ** v 4.82 关键bug修复
    // 解决lw W-E阶段数据前递（L1-L2-A三条指令）时，L2处于M阶段产生总线访问暂停，释放后不满足前递条件的问题
    // 解决措施：将前递修改为：修改数据源,用特殊流水代替普通流水
    repair_flopenrc u_repair_flopenrc(
        .clk(clk),
        .rst(rst),
        .cpu_en(cpu_en),
        .en(~hold_de),
        .clear(bubble_e),

        .bus_wait(bus_wait),
        .forwardAE(forwardAE),
        .forwardBE(forwardBE),
        .RF_data_o1D(RF_data_o1D),
        .RF_data_o2D(RF_data_o2D),
        .RF_data_iW(ForwardValueW),

        .RF_data_o1E(RF_data_o1E),
        .RF_data_o2E(RF_data_o2E)
    );

    // pc_src_selE
    pc_src u_pc_src(
        .branch_sel(branch_selE),
        .jump_sel(jump_selE),
        .jr_sel(jr_selE),
        .eret(eret_selE),
        .interrupt_accept(interrupt_acceptD),
        .pc_src_sel(pc_src_selE)
    );

    // pc_iE
    mux6 #(.WIDTH(32)) u_mux6_pc_iE (
        .data_i1(32'h0180),  // exception_target
        .data_i2(pc_eretE), 
        .data_i3(pc_jrE), 
        .data_i4(pc_jumpE), 
        .data_i5(pc_branchE), 
        .data_i6(pc_plus4F), 
        .sel(pc_src_selE), 
        .data_o(pc_iE)
    );



    // =========指令执行模块===========

    // pc 一级延迟
    pc u_pc(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_pc), .pc_i(pc_iE), .pc_o(pc_oF));
    
    adder u_adder_plus4(
        .add_i1(pc_oF), 
        .add_i2(32'd4), 
        .add_o(pc_plus4F)
        );
    
    // v 5.1 更改为F-D流水
    flopenrc #(32) u_flopenrc_pc_plus4D(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_fd), .clear(1'b0), .din(pc_plus4F), .dout(pc_plus4D));

    assign rf_write_enW = validW && reg_write_enW;
    Regfile u_Regfile(
        .clk(clk), 
        .rst(rst),
        .w_en(rf_write_enW),
        .cpu_en(cpu_en),
        .RF_address1(rsD),
        .RF_address2(rtD), 
        .RF_address3(RF_address3W),
        .RF_data_i(RF_data_iW),
        .RF_data_o1(RF_data_o1D), 
        .RF_data_o2(RF_data_o2D)
        );


    // D -> E 流水线触发器
    // 延迟变量 imm_extD rsD rtD rdD pc_plus4D shamtD
    flopenrc #(32) u_flopenrc_sign_extE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(imm_extD), .dout(imm_extE));

    flopenrc #(5) u_flopenrc_rsE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(rsD), .dout(rsE));
    flopenrc #(5) u_flopenrc_rtE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(rtD), .dout(rtE));
    flopenrc #(5) u_flopenrc_rdE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(rdD), .dout(rdE));
    flopenrc #(5) u_flopenrc_shamtE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(shamtD), .dout(shamtE));

    flopenrc #(32) u_flopenrc_pc_plus4E(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(pc_plus4D), .dout(pc_plus4E));

    // 跳转指令
    flopenrc #(32) u_flopenrc_pc_branchE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(pc_branchD), .dout(pc_branchE));
    flopenrc #(32) u_flopenrc_pc_jumpE(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_de), .clear(bubble_e), .din(pc_jumpD), .dout(pc_jumpE));
    

    // E -> M 流水线触发器  
    // 延迟变量  DM_data_iE RF_address3E early_resultE
    flopenrc #(32) u_flopenrc_early_resultM(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_em), .clear(1'b0), .din(early_resultE), .dout(early_resultM));
    flopenrc #(32) u_flopenrc_DM_data_iM(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_em), .clear(1'b0), .din(DM_data_iE), .dout(DM_data_iM));
    flopenrc #(5) u_flopenrc_RF_address3M(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_em), .clear(1'b0), .din(RF_address3E), .dout(RF_address3M));

    // M -> W 数据存储器延迟同步
    // 延迟变量  RF_address3M  early_resultM DM_data_oM
    flopenrc #(32) u_flopenrc_early_resultW(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(1'b1), .clear(bubble_w), .din(early_resultM), .dout(early_resultW));
    flopenrc #(5) u_flopenrc_RF_address3W(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(1'b1), .clear(bubble_w), .din(RF_address3M), .dout(RF_address3W));

    flopenrc #(32) u_flopenrc_DM_data_oW(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(1'b1), .clear(bubble_w), .din(DM_data_oM), .dout(DM_data_oW));

    //  pc F-> D
    wire [31:0] pc_oD;
    flopenrc #(32) u_flopenrc_pc_oD(.clk(clk), .rst(rst), .cpu_en(cpu_en), .en(~hold_fd), .clear(1'b0), .din(pc_oF), .dout(pc_oD));



    // ====R====
    alu u_alu(
        .alu_control(alu_controlE),
        .alu_data_i1(alu_src_i1E),
        .alu_data_i2(alu_src_i2E),
        .shamt(shamtE),
        .zero(zeroE),
        .alu_data_o(alu_resultE)
    );
    
    // early_result
    mux4 #(32) u_mux4_early_result(
        .data_i1(alu_resultE),
        .data_i2(alu_resultE),
        .data_i3(pc_plus4E),
        .data_i4(cp0_rdataE),
        .sel(reg_data_muxE),
        .data_o(early_resultE)
    );

    // lw sw
    ImmExt u_ImmExt(.ext_i(lw_offsetD), .imm_zero_sel(imm_zero_extD), .ext_o(imm_extD));

    // alu_src_muxE
    mux2 #(32) u_mux2_alu_data_i2 (
        .data_i1(imm_extE), 
        .data_i2(alu_src_i0E), 
        .sel(alu_src_muxE), 
        .data_o(alu_src_i2E)
    );

    // [1:0] RF_data_iW
    assign RF_data_srcW = (reg_data_muxW == 2'b01);
    mux2 #(32) u_mux2_RF_data_i (
        .data_i1(DM_data_oW), 
        .data_i2(early_resultW), 
        .sel(RF_data_srcW), 
        .data_o(RF_data_iW)
    );

    // [1:0] reg_dst_muxE
    mux4 #(5) u_mux4_RF_address3 (
        .data_i1(rtE), 
        .data_i2(rdE), 
        .data_i3(5'd31), 
        .data_i4(5'd0), 
        .sel(reg_dst_muxE), 
        .data_o(RF_address3E)
    );

    // ====beq & bne====
    assign branch_selE = validE && !hold_de && branchE && (zeroE ^ branch_neE);


    sl2 u_sl2_branch(
        .sl2_i(imm_extD),
        .sl2_o(imm_ext_sl2D)
    );

    adder u_adder_branch(
        .add_i1(imm_ext_sl2D), 
        .add_i2(pc_plus4D), 
        .add_o(pc_branchD)
    );

    // ====jump====

    sl2 u_sl2_jump(
        .sl2_i(instrD), // 25:0(32)
        .sl2_o(jump_sl2D) // 27:0
    );

    assign pc_jumpD = {pc_plus4D[31:28], jump_sl2D[27:0]};
    assign jump_selE = validE && !hold_de && jumpE;

    // ====jr====
    assign pc_jrE = alu_src_i1E;
    assign jr_selE = validE && !hold_de && jrE;  // 未暂停时允许 jr 跳转

    // ====mfc0 mtc0====
    assign cp0_weE = cp0_write_fireE && !hold_em; // 暂停条件下不写cp0

    cp0 u_cp0(
        .clk(clk),
        .rst(rst),
        .cpu_en(cpu_en),
        .interrupt_accept(interrupt_acceptD),
        .eret(eret_fireE),
        .epc_i(pc_oD),
        .epc_o(pc_eretE),
        .cp0_status(cp0_status),
        .cp0_we(cp0_weE),
        .cp0_addr(rdE),
        .cp0_wdata(alu_src_i0E),
        .cp0_rdata(cp0_rdataE)
    );

    // HAZARD
    Hazard u_Hazard(
        .rsD(rsD), 
        .rtD(rtD),
        .rsE(rsE),
        .rtE(rtE),
        .used_rsD(used_rsD),
        .used_rtD(used_rtD),
        .RF_address3E(RF_address3E), 
        .RF_address3M(RF_address3M), 
        .RF_address3W(RF_address3W), 
        .reg_write_enE(reg_write_enE), 
        .reg_write_enM(reg_write_enM), 
        .reg_write_enW(reg_write_enW), 
        .reg_data_muxE(reg_data_muxE),
        .reg_data_muxM(reg_data_muxM),
        .branch_selE(branch_selE),
        .jump_selE(jump_selE),
        .jr_selE(jr_selE),
        .validD(validD),
        .validE(validE),
        .validM(validM),
        .validW(validW),
        .branchE(branchE),
        .eretD(eretD),
        .eret_selE(eret_selE),
        .cp0_write_fireE(cp0_write_fireE),
        // out
        .forwardAE(forwardAE),
        .forwardBE(forwardBE),
        .stall(stall), 
        .redirectE(redirectE)
    );

    // valid_pipeline 
    assign {validD, validE, validM, validW} = valid_signs;

    Valid_pipeline u_Valid_pipeline(
        .clk(clk),
        .rst(rst),
        .cpu_en(cpu_en),
        .stall(stall),
        .redirectE(redirectE),
        .bus_wait(bus_wait),
        .interrupt_acceptD(interrupt_acceptD),
        .valid_signs(valid_signs),
        .hold_front(hold_front),
        .hold_pc(hold_pc),
        .hold_fd(hold_fd),
        .hold_de(hold_de),
        .hold_em(hold_em),
        .bubble_e(bubble_e),
        .bubble_w(bubble_w)
    );
    
    // 前递数据
    assign ForwardValueM = early_resultM;
    assign ForwardValueW = RF_data_iW;

    // 前递E
    mux4 #(32) u_mux2_alu_src1 (
        .data_i1(RF_data_o1E), 
        .data_i2(ForwardValueM), 
        .data_i3(ForwardValueW), 
        .data_i4(32'd0), 
        .sel(forwardAE), 
        .data_o(alu_src_i1E)
    );

    mux4 #(32) u_mux2_alu_src0 (
        .data_i1(RF_data_o2E), 
        .data_i2(ForwardValueM), 
        .data_i3(ForwardValueW), 
        .data_i4(32'd0), 
        .sel(forwardBE), 
        .data_o(alu_src_i0E)
    );

endmodule