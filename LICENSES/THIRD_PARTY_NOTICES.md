# Third-party notices

This repository contains components with different licensing terms. There is no single license for the repository as a whole.

| Component | Location | Terms / source |
| --- | --- | --- |
| FFT | `FPGA/adc_spectrum.v` | Based on work by `owocomm-0` in [fpga-fft](https://github.com/owocomm-0/fpga-fft/tree/master), under CC BY-NC-SA 2.0; see [FFT license notice](FFT-CC-BY-NC-SA-2.0.txt). This project adapts the FFT for a 64-point ADC spectrum display. |
| Tetris | `FPGA/game1_tetris.v`, `FPGA/game1_display.v` | Separately permitted for non-commercial use and public sharing, provided it is not sold; see [Tetris permission](TETRIS-PERMISSION.md). |
| Pacman | `FPGA/game2_pacman.v`, `FPGA/game2_display.v` | MIT License; copyright notice and full terms are in [PACMAN-MIT.txt](PACMAN-MIT.txt). |

The VB application also depends on NuGet packages. Package binaries are not vendored here; restore them from `VB/Final_project/packages.config` and observe each package's own license.
