# FPGA TDC · 双通道时间数字转换器

**目前仅实现独立 TDC 核，尚未上板标定。** 两路输入各由 96 个 CARRY4 构成延迟链，输出粗周期数和两路原始相位码。尚无板测分辨率、精度、线性度或抖动数据。

Standalone START/STOP time-to-digital converter for Xilinx 7-series FPGAs. **Uncalibrated.** Includes a self-checking SystemVerilog testbench and a Vivado out-of-context build.

[核心源码](rtl/tdc.sv) · [自检仿真](sim/tb_tdc.sv) · [验证记录](docs/verification.md) · [如何引用](#引用与授权)

## 先看一次测量

![XSim 首组有效测量。输入相差 15.7 ns，解码事件相差 3 拍，输出为 15 ns 的模型值。](docs/first-pair.svg)

图中 START 与 STOP 相隔 15.7 ns。功能仿真里的进位链没有实际器件的逐级传播延迟，两路都读到 384。解码事件分别在 42 ns 和 57 ns 出现，相差 3 拍。72 ns 时结果有效，模型给出 15 ns。这个差异说明了为什么仅凭仿真无法确定细分精度。

## 使用接口

直接例化 [`tdc`](rtl/tdc.sv) 即可。提供稳定的 200 MHz 采样时钟和两个待测边沿，无需额外的发射控制、启动命令或板级封装。

| 端口 | 方向和位宽 | 含义 |
| --- | --- | --- |
| `clk` | 输入 1 位 | 200 MHz，周期 5 ns |
| `reset` | 输入 1 位 | 同步高有效，至少覆盖一个上升沿。复位时将两个事件输入保持为低 |
| `start_signal`、`stop_signal` | 各输入 1 位 | 异步上升沿，下一次事件前需回到低电平 |
| `result_valid` | 输出 1 位 | 高电平的每一拍对应一组新数据。可连续有效 |
| `coarse_count` | 输出 8 位 | 本次 START 和 STOP 之间的整周期数，范围 0 至 255 |
| `start_code`、`stop_code` | 各输出 9 位 | 两路采样字中置位的抽头数，范围 0 至 384 |
| `nominal_ps` | 有符号输出 22 位 | 按固定系数换算的估算值，未校准 |
| `timeout` | 输出 1 位 | 等待 STOP 超时脉冲。该拍不产生结果，数据保持上次读数 |

[采样](rtl/delay_line.sv) → [解码](rtl/decoder.sv) → [配对与计算](rtl/interval_meter.sv)

- 每路使用 384 个抽头和两级采样寄存器。第一个抽头的上升沿选中一个采样字，七级流水线统计置位数。最低抽头缺失可能导致漏选或晚选。
- 空闲时忽略孤立的 STOP。收到 START 后保留首次起始码，等待同拍或之后的第一个 STOP。等待期间不接收新的 START。第 255 拍仍可接受 STOP，逾期丢弃当前测量。
- 粗细时间的示例换算为 `nominal_ps = 5000 × coarse_count + 17 × (start_code − stop_code)`。**17 ps 是假设的每抽头系数**。未校准的通道偏移和量化误差可能产生负值，保留符号可避免负值回绕。做后续校准时应保存三个原始字段。
- 实际输入脉宽、可分辨的最短间隔及重复率需实测。两个边沿进入同一个采样周期时，零延迟功能模型不能还原周期内的先后关系。

## 复现

本例使用 Vivado 2022.2、Windows PowerShell 和 `xc7z020clg484-1`。安装对应器件支持并将 Vivado 的 `bin` 目录加入当前终端的搜索路径，或将该目录作为 `-VivadoBin` 传给 PowerShell 脚本。在仓库根目录运行以下命令，每次指定一个尚不存在的输出目录。

```powershell
.\scripts\build.ps1 -OutDir .\build\first
python .\scripts\check_wave.py .\build\first\sim\batch.vcd
```

第一行执行仿真、独立综合、布局布线和检查。第二行可选，使用 Python 3 标准库复核测试波形。只需要仿真时，可运行 `.\scripts\sim.ps1 -OutDir .\build\sim-only`。

| 输出 | 用途 |
| --- | --- |
| `hardware/project/tdc_core.xpr` | 设计顶层 `tdc`，仿真顶层 `tb_tdc` |
| `hardware/reports/` | 布线、时序、资源、DRC、采样路径及延迟链位置核对 |
| `sim/sim.log`、`sim/batch.wdb`、`sim/batch.vcd` | 自检日志、XSim 波形及可独立检查的波形 |

[示例约束](constraints/tdc_ooc.xdc) 用于模块独立实现。集成时须根据实际时钟、器件、可用列和外围接口重建约束，重新检查布线并标定。本仓库不包含板级引脚分配或位流。

## 引用与授权

在其他仓库、论文、报告或课程项目中引用或使用本设计时，请注明来源并附上所用的提交号。建议格式如下。

> yinQEn. *fpga-tdc — Uncalibrated FPGA time-to-digital converter*. GitHub. https://github.com/yinQEn/fpga-tdc

可使用 [CITATION.cff](CITATION.cff) 获取引用信息。本仓库暂未授予通用开源许可。除相关法律和平台条款已允许的情形外，复制、修改、再分发或用于产品前请先取得相应授权。注明出处本身不替代授权。

本实现基于既有实验思路重写，RTL、验证脚本和说明使用了 AI 辅助。
