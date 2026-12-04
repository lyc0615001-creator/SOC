# MIPS SoC 学习项目

## 项目介绍

从一个 32 位 MIPS CPU 出发，逐步扩展为包含存储、外设、DMA 和 NPU 的 SoC。本仓库用于个人学习和开发留档，记录架构调整、上板验证及性能测试过程。项目已在 FPGA 上进行功能与性能验证，同时在 Linux 下使用 ASIC EDA 工具链开展 RTL 检查、综合及静态时序分析。

主要内容：

- 五级流水 CPU，支持数据前递、冒险暂停和基础中断处理。
- AXI-Lite 总线、UART、定时器、BRAM，以及基于 MIG 的 DDR3 访问。
- DMA、DDR 读缓冲和 D-cache。
- 基于 4×4 脉动阵列的 NPU，通过分块完成 8×8 INT8 矩阵乘法，使用 INT32 累加。
- 自检与性能测试程序，通过串口输出结果。

FPGA 开发使用 Vivado 2023.1，目标器件为 XC7A35T，CPU 工作频率为 50 MHz。

## 文件目录

```text
new/
├── soc.v                   # SoC 顶层
├── clk_rst_manage.v        # 时钟与复位管理
├── cpu_core/               # CPU 流水线与控制逻辑
├── axi/                    # AXI-Lite 桥接与外设访问
├── ddr/                    # DDR 访问与跨时钟域处理
├── dma/                    # DMA、缓存及相关统计
├── npu/                    # 矩阵计算与数据装载模块
├── slave/                  # 存储及外设接口
├── exception/              # CP0、中断与定时器
├── uart/                   # 串口模块
├── cpu_tests/              # CPU 测试及 MEM 指令镜像
├── ip/                     # 用于静态检查的 IP 接口 stub
├── common/                 # 公共模块
├── video/                  # 视频相关模块
└── tmp/                    # 临时文件
```

## 开发与分析环境

| 工具 / 工艺库 | 用途 | 版本 |
|---|---|---|
| AMD/Xilinx Vivado | FPGA 综合、实现与上板验证 | 2023.1 |
| Synopsys VCS | RTL / 门级仿真 | O-2018.09-SP2 |
| Synopsys Verdi | 波形查看与 RTL / 网表调试 | O-2018.09-SP2 |
| Synopsys SpyGlass | Lint、CDC / RDC 静态检查 | L-2016.06 |
| Synopsys Design Compiler | 逻辑综合、技术映射与面积分析 | O-2018.06-SP1 |
| Synopsys PrimeTime | 布局前静态时序分析（STA） | O-2018.06-SP1 |
| TSMC 标准单元库 | ASIC 综合与 STA | 90 nm，`typical.db` |

ASIC 部分用于学习和设计分析，结果以所选核心、工艺库及约束为范围，不代表完成芯片流片。

## 使用说明

以 `new/soc.v` 为顶层，结合 Vivado IP、板卡引脚和时钟约束建立工程。根据测试目的选择启动 MEM 文件，上板后通过串口查看自检或性能结果。

`new/ip` 中的 stub 仅描述 IP 接口，不能代替上板所需的真实 IP。ASIC 分析时，厂商 IP 按工具配置作为黑盒处理。

本项目以学习和实验为主，支持的指令与功能范围以代码及验证记录为准。

## CPU架构图

<img width="1749" height="1097" alt="image" src="https://github.com/user-attachments/assets/085333bf-02df-46e7-8fe3-835ff14e5f94" />
