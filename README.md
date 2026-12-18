# FPGA UART System

這個專題由 Visual Basic 電腦端程式與 Artix-7 FPGA 程式組成，透過 UART 連線，提供 LED／七段顯示器控制、電腦資訊與 ADC 監看，以及 VGA 遊戲和 ADC 頻譜視覺化。

## 專案內容

| 資料夾 | 內容 |
| --- | --- |
| [`VB/`](VB/) | Visual Basic Windows Forms 電腦端程式 |
| [`FPGA/`](FPGA/) | Verilog RTL、Vivado 專案、腳位約束、模擬測試 |
| [`docs/`](docs/) | 使用指南、系統架構、UART 協定與專題圖表 |
| [`LICENSES/`](LICENSES/) | 第三方元件授權與許可說明 |

## 主要功能

- 透過 UART 以 38400 baud、8N1 傳送控制指令及監測資料。
- FPGA 使用 XADC 讀取 VAUX1；ADC Monitor 顯示 64 點時域波形與 64 點 FFT 頻譜。
- VGA 待機畫面及俄羅斯方塊、吃豆人遊戲。
- VB 端提供模式選擇、序列埠連線、CPU／系統監測及 ADC 數值顯示。

## 建置與執行

### FPGA

1. 使用 Vivado 開啟 [`FPGA/Final_project_PL.xpr`](FPGA/Final_project_PL.xpr)。
2. 確認目標器件 `xc7a35tcsg324-1`、100 MHz 時脈及板卡腳位約束符合實際硬體。
3. 重新執行 synthesis、implementation 和 Generate Bitstream，檢查 DRC／時序後再燒錄。
4. RTL 修改後可在 Vivado Tcl Console 執行 `FPGA/rebuild_bitstream.tcl`，以目前來源乾淨重建。

### VB 電腦端

1. 使用 Visual Studio 開啟 [`VB/Final_project.slnx`](VB/Final_project.slnx)。
2. 還原 `packages.config` 所列 NuGet 套件，並安裝 .NET Framework 4.7.2 targeting pack。
3. 建置並啟動程式，選擇 FPGA 對應的 COM 埠及 38400 baud。

## 文件

- [功能與操作指南](docs/user-guide.md)
- [系統架構](docs/architecture.md)
- [UART 通訊協定](docs/uart-protocol.md)
- [FPGA 設計與工作原理](FPGA/fpga-design.md)
- [第三方授權及許可](LICENSES/THIRD_PARTY_NOTICES.md)

## 授權說明

此儲存庫包含不同授權或個別許可的元件，因此**沒有宣告整個儲存庫適用單一授權**。FFT 相關內容與 Tetris 來源均受非商業使用限制；請閱讀 [`LICENSES/`](LICENSES/) 內各元件說明，不要將整個專題或其受限元件用於販售。
