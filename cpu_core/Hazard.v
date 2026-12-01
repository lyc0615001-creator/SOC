`timescale 1ns / 1ps
//////////////////////////////////////////////////////////////////////////////////
// Company: 
// Engineer: 
// 
// Create Date: 2026/09/19 15:20:46
// Design Name: 
// Module Name: Hazard
// Project Name: 
// Target Devices: 
// Tool Versions: 
// Description: 
// 
// Dependencies: 
// 
// Revision:
// Revision 0.01 - File Created
// Additional Comments:
// 
//////////////////////////////////////////////////////////////////////////////////


module Hazard(
        input [4:0] rsD, rtD,
        input [4:0] rsE, rtE,
        input used_rsD, used_rtD,
        input [4:0] RF_address3E, RF_address3M, RF_address3W,
        input reg_write_enE, reg_write_enM, reg_write_enW,
        input [1:0] reg_data_muxE, reg_data_muxM,
        input branch_selE, jump_selE, branchE, jr_selE, eretD,
        input eret_selE, cp0_write_fireE,
        input validD, validE, validM, validW,
        output [1:0] forwardAE, forwardBE,
        output stall, redirectE
    );

    wire hazardE, hazardM;
    wire m_matchA, m_matchB;

    // F D E M W

    // R + jal数据冒险
    // 原因：当前指令写入地址为下一指令读取地址 需要数据前递
    // 前递D阶段架构 E/M/DM/W + normal -> D 共五种情况

    // 判断条件，以E阶段前递为例 ： RF_address3E !=0 && RF_address3E == rsD/rtD && w_enE && !lw
    // 定义 forwardAD 000-normal  001-E  010-M  011-DM  100-W 
    // ** v2.2 删除W阶段前递，使用同周期读写判断

    // assign forwardAD = (validM && reg_write_enM && (reg_data_muxM != 2'b01 ) && (RF_address3M != 5'b0) && (RF_address3M == rsD)) ? 2'b10 : 2'b00;
    
    // assign forwardBD = (validM && reg_write_enM && (reg_data_muxM != 2'b01) && (RF_address3M != 5'b0) && (RF_address3M == rtD))  ? 2'b10 : 2'b00;

    // lw 数据冒险
    // 原因： 如果当前指令所需数据来自上一条指令lw，那么普通的数据前递无法解决问题，因为lw指令在E/M阶段只有地址 
    // 解决措施： 流水线暂停，将当前指令及之后的指令暂停，并invalid一条E阶段指令

    // D阶段判别架构
    // 判断条件： (reg_write_enE &&  RF_adress3E == rsD || RF_adress3E == rtD) or (reg_write_enM &&  RF_adress3M == rsD || RF_adress3M == rtD)

    // assign hazardE = validD && validE && reg_write_enE && reg_data_muxE && (RF_address3E != 5'b0) && ((used_rsD && RF_address3E == rsD) || (used_rtD && RF_address3E == rtD));
    // assign hazardM = validD && validM && reg_write_enM && reg_data_muxM && (RF_address3M != 5'b0) && ((used_rsD && RF_address3M == rsD) || (used_rtD && RF_address3M == rtD));

    // assign stall = hazardE || hazardM;

    // ** v3.1 前递E架构 仅针对lw指令的DM阶段前递
    // 目的：使得lw-use少暂停一个回合（仅针对lw-R）
    // 判断条件：DM阶段写地址非0 且等于E阶段读地址 && 指令有效 && 写指令

    // addi $t0 $zero 11
    // addi $t0 $zero 1
    // add $t2 $to $t1
    // 正常1指令前递D给2，2指令前递D给3. 加入E阶段前置后，随后又会1指令前递E给3，引起错误
    // 判断条件 发现在DM前递E时，先判断M是否已和E匹配，1则代表上一轮已经发生D前递

    // assign m_matchA = validM && reg_write_enM && (RF_address3M != 5'b0) && (RF_address3M == rsE);
    // assign m_matchB = validM && reg_write_enM && (RF_address3M != 5'b0) && (RF_address3M == rtE);

    // assign forwardAE = (validM && reg_write_enM && (reg_data_muxM != 2'b01 ) && (RF_address3M != 5'b0) && (RF_address3M == rsE)) ? 2'b01 : // 只针对非LW
    //                    (validW && reg_write_enW && (reg_data_muxW == 2'b01) && (RF_address3W != 5'b0) && (RF_address3W == rsE) && !m_matchA) ? 2'b10 : 2'b00; //DM前递必须要求不能覆盖更前级处于stall的前递
    // assign forwardBE = (validM && reg_write_enM && (reg_data_muxM != 2'b01 ) && (RF_address3M != 5'b0) && (RF_address3M == rtE)) ? 2'b01 :
    //                    (validW && reg_write_enW && (reg_data_muxW == 2'b01) && (RF_address3W != 5'b0) && (RF_address3W == rtE) && !m_matchB) ? 2'b10 : 2'b00;

    // assign hazardE = validD && validE && reg_write_enE && (RF_address3E != 5'b0) && ((used_rsD && RF_address3E == rsD) || (used_rtD && RF_address3E == rtD));
    // assign hazardM = validD && validM && reg_write_enM && (reg_data_muxM == 2'b01) && (RF_address3M != 5'b0) && ((used_rsD && RF_address3M == rsD) || (used_rtD && RF_address3M == rtD));

    // v4.10 当DE关联时，E为lw指令 一律暂停；D为跳转指令 也暂停；其他情况放行
    // assign stall = ((branchE || jrE || (reg_data_muxE == 2'b01)) && hazardE) || ((branchE || jrE) && hazardM) || (validD && eretD && cp0_write_fireE);

    // beq jump 控制冒险
    // 原因：当前执行beq或jump，需要生成一个redirectD信号，无效之后的两条指令
    // 解决措施：进行redirectD操作使得下一周期的validIM、validD为0

    // D阶段判别架构
    // 判断条件：branch_selD || jump_selD

    // assign redirectE = (jump_selE || branch_selE || jr_selE || eret_selE);



    // ***v5.3 最终版 五级流水+E级前递架构
    // 不划分前递D和前递E，R数据冒险、lw数据冒险、跳转控制冒险统一前递E，具体如下：
    // R数据冒险   M-E前递，W-E前递
    // lw数据冒险  M-E暂停一拍，然后使用W-E前递； W-E直接前递
    // 跳转指令    M-E前递，遇到lW则暂停一拍后W-E前递；W-E直接前递

    // 针对forwardAE只需要指定两种前递方案：M-E和W-E

    assign forwardAE = (validM && reg_write_enM && (reg_data_muxM != 2'b01 ) && (RF_address3M != 5'b0) && (RF_address3M == rsE)) ? 2'b01 : // 只针对非LW，因为lW指令的M阶段数据无效
                       (validW && reg_write_enW && (RF_address3W != 5'b0) && (RF_address3W == rsE)) ? 2'b10 : 2'b00;                       // 标准W-E前递，针对所有情况
    assign forwardBE = (validM && reg_write_enM && (reg_data_muxM != 2'b01 ) && (RF_address3M != 5'b0) && (RF_address3M == rtE)) ? 2'b01 :
                       (validW && reg_write_enW && (RF_address3W != 5'b0) && (RF_address3W == rtE)) ? 2'b10 : 2'b00;

    // lw的冒险判断 仅M-E关联情况下需要判断暂停
    // 本方案选择在 E-D阶段进行判别，然后进入M-D -> 依旧W-E完成前递  （利用同周期读写保证上上条的前递能成功到D）
    assign hazardE = validD && validE && reg_write_enE && (reg_data_muxE == 2'b01) && (RF_address3E != 5'b0) && ((used_rsD && RF_address3E == rsD) || (used_rtD && RF_address3E == rtD));
    // assign hazardM = validE && validM && reg_write_enM && (reg_data_muxM == 2'b01) && (RF_address3M != 5'b0) && ((used_rsE && RF_address3M == rsE) || (used_rtE && RF_address3M == rtE));

    // 暂停包括两种情况 M-E关联时：M为lw指令，无论E为什么指令都要暂停；cp0返回遇到写cp0时需要暂停
    assign stall = hazardE || (validD && eretD && cp0_write_fireE);

    // 重定向 注：E阶段的重定向需要flush两条指令
    assign redirectE = (jump_selE || branch_selE || jr_selE || eret_selE);

endmodule
