# FPGA 端設計與工作原理

[返回首頁](../README.md)｜[系統架構](../docs/architecture.md)｜[UART 協定](../docs/uart-protocol.md)

## 系統概覽

```text
                  UART：38400、8N1
  VB 電腦介面  <-------------------->  FPGA
                                          |
         按鈕 --------------------------> |
         類比輸入 --> FPGA 內部 XADC ---> |
                                          +--> LED
                                          +--> 七段顯示器
                                          +--> VGA 螢幕
```

- **VB 電腦端**：提供 COM 埠連線、模式選擇、控制畫面與監測資料顯示。
- **UART**：電腦送出模式與控制資料；ADC Monitor 模式下 FPGA 會回傳量測資料。
- **FPGA**：接收及解析資料，控制板上輸入／輸出，產生遊戲與待機 VGA 畫面。

## FPGA 頂層狀態機

頂層為 [uart_demo.v](uart_demo.v)。`mode` 使用 3 個位元表示目前模式，`rst_n` 為低時重置至 `IDLE`。收到一個完整 UART 位元組後，`rx_done` 產生單週期脈衝，頂層依當前模式解讀 `rx_data`。

```text
                         0x01  ──> LED_TEST
                         0x02  ──> SEG_TEST
                         0x04  ──> CPU_MONITOR
復位 ──> IDLE ────────── 0x05  ──> ADC_MONITOR
                         0x06  ──> GAME1
                         0x07  ──> GAME2

任一模式收到 0x00 或 0xF0 ──> IDLE
```

| `mode` 值 | 狀態 | 進入指令 | FPGA 功能 |
| --- | --- | --- | --- |
| `3'd0` | `IDLE` | 復位或返回 | 等待模式指令，VGA 顯示 DVD 待機畫面 |
| `3'd1` | `LED_TEST` | `0x01` | 控制 LED 與跑馬燈 |
| `3'd2` | `SEG_TEST` | `0x02` | 接收十六進位資料，執行七段特效 |
| `3'd3` | 未使用 | `0x03` 未實作 | 保留，不會進入此模式 |
| `3'd4` | `CPU_MONITOR` | `0x04` | 接收 CPU 資料框，供七段顯示 |
| `3'd5` | `ADC_MONITOR` | `0x05` | 讀取 XADC，更新 LED、回傳量測值並以 VGA 顯示時域與頻域圖 |
| `3'd6` | `GAME1` | `0x06` | 執行俄羅斯方塊 |
| `3'd7` | `GAME2` | `0x07` | 執行吃豆人 |

模式選擇指令只在 `IDLE` 生效；切換不同功能時須先返回 `IDLE`。`0xF0` 和 `0x00` 在各模式具有返回優先權，停止目前模式並清除相關狀態；兩者對 FPGA 都是回到 `IDLE`，差別在於 VB 端分別保持或關閉序列埠。

## UART 接收與資料意義

### 位元組接收原理

- 外部 `PC_Uart_rxd` 先經過兩級暫存器同步至 100 MHz 系統時脈，再由 [rx_top.v](rx_top.v) 接收。
- [rx_band_gen.v](rx_band_gen.v) 以 100 MHz 計數產生取樣時點：每位元約 2604 個時脈週期，對應約 38400 bps。
- 傳輸格式為 **8N1**：1 個起始位、8 個資料位、無同位檢查及 1 個停止位；資料位元由 D0 開始。
- [rx_ctl.v](rx_ctl.v) 的接收狀態依序為 `IDLE → BEGIN → DATA0～DATA7 → END → BFREE → IDLE`。`BEGIN` 在起始位中央確認低電位，`END` 確認停止位為高後產生接收完成訊號。

### 不同模式如何解讀資料

同一個位元組會依**目前模式**有不同意義，例如 `0x30` 在 LED_TEST 代表跑馬燈速度，在 SEG_TEST 則是 ASCII 字元 `0`。一般模式及控制指令是原始位元組，不是十六進位文字。

| 目前模式 | 方向 | 資料 | 意義 |
| --- | --- | --- | --- |
| 全部模式 | 電腦 → FPGA | `0x00`、`0xF0` | 回到 IDLE；VB 分別執行中斷連線或返回選單 |
| `IDLE` | 電腦 → FPGA | `0x01`、`0x02`、`0x04`～`0x07` | 選擇上表對應模式 |
| `LED_TEST` | 電腦 → FPGA | `0x10`～`0x17` | 切換 LED0～LED7 |
| `LED_TEST` | 電腦 → FPGA | `0x20`～`0x29`、`0x30` | 暫停或選擇跑馬燈速度 |
| `LED_TEST` | 電腦 → FPGA | `0x2A` | 反轉跑馬燈方向 |
| `SEG_TEST` | 電腦 → FPGA | ASCII `0`～`9`、`A`～`F`、`a`～`f` | 將字元轉成四位元十六進位數並更新顯示 |
| `SEG_TEST` | 電腦 → FPGA | `0xA1`、`0xA2` | 分別啟動流水或倒數 |
| `CPU_MONITOR` | 電腦 → FPGA | 53 個 ASCII 位元組 | CPU／系統監測資料框，格式見下方 |
| `ADC_MONITOR` | FPGA → 電腦 | 7 個 ASCII 位元組 | ADC 量測資料框，格式見下方 |
| `GAME1`、`GAME2` | 實體按鈕 → FPGA | 按鈕按下脈衝 | 遊戲操作；UART 用於模式選擇及返回／中斷 |

各跑馬燈速度、資料欄位與格式的完整定義見 [UART 協定](../docs/uart-protocol.md)。目前沒有 FPGA 的指令確認回覆，VB 寫入成功不代表 FPGA 已成功切換。

## LED 控制原理

在 `LED_TEST` 中，`led_state` 保存低八顆 LED 的狀態；收到 `0x10`～`0x17` 時，對應的位元反相。高八顆 LED 由 `chase_state` 控制，進入模式時 LED8（K1）亮起、跑馬燈暫停。

`chase_period` 決定相鄰 LED 的移動間隔，`chase_count` 在 100 MHz 下計數；到達間隔後，`chase_state` 循環移位。`0x20` 將週期設為零並保留亮燈位置，`0x2A` 切換方向。實際各指令時間以 [UART 協定](../docs/uart-protocol.md#led_test) 為準。

| 指令 | 每次移動間隔 | 指令 | 每次移動間隔 |
| --- | ---: | --- | ---: |
| `0x20` | 暫停 | `0x26` | 0.1 秒 |
| `0x21` | 10 秒 | `0x27` | 0.05 秒 |
| `0x22` | 5 秒 | `0x28` | 0.01 秒 |
| `0x23` | 3 秒 | `0x29` | 0.005 秒 |
| `0x24` | 1 秒 | `0x30` | 0.001 秒 |
| `0x25` | 0.5 秒 | `0x2A` | 反轉方向 |

## 七段顯示與特效狀態機

[Seg_Display.v](Seg_Display.v) 以掃描時脈輪流選擇八位顯示器，將數字透過 [hex_seg7.v](hex_seg7.v) 轉為段碼。SEG_TEST 收到合法 ASCII 字元時，頂層把 `seg_test_data` 左移四位並加入新數字；一般顯示時左四位為 `2000`，右四位為接收值。

`seg_effect` 為獨立的特效狀態機：

```text
                  0xA1 ──> SEG_SWEEP ─────────┐
SEG_READY ────────┤                           ├──> SEG_FLASH ──> SEG_READY
                  0xA2 ──> SEG_COUNTDOWN ─────┘
                           （數值為零時直接進入 SEG_FLASH）
```

| 狀態 | 進入條件 | 行為及下一狀態 |
| --- | --- | --- |
| `SEG_READY` | 進入模式或特效結束 | 接收數字；`0xA1` 進入 `SEG_SWEEP`，`0xA2` 依目前數值進入倒數或閃爍 |
| `SEG_SWEEP` | 收到 `0xA1` | 由左至右逐位點亮 A～G、dp，每段 0.2 秒；64 段完成後進入 `SEG_FLASH` |
| `SEG_COUNTDOWN` | 收到 `0xA2` 且數值非零 | 十六進位數值每 0.1 秒減一，到零後進入 `SEG_FLASH` |
| `SEG_FLASH` | 流水完成、倒數到零或從零開始倒數 | 全亮／全暗各 0.5 秒，重複兩次；清除數值並回 `SEG_READY` |

特效進行時忽略一般數字及其他特效命令；收到 `0x00`、`0xF0` 或離開模式時重置特效。

## CPU Monitor 接收原理

[cpu_monitor.v](cpu_monitor.v) 處理來自 VB 的監測資料框：

```text
@ + 7 欄 × 7 個 ASCII 字元 + 2 個 ASCII 十六進位校驗碼 + #
    └──────── 49 位元組 ────────┘
```

七欄依序為 CPU 使用率、CPU 速度、CPU 溫度、行程數、執行緒數、控制代碼數及運作時間；各欄位單位與編碼見 [UART 協定](../docs/uart-protocol.md#cpu-monitor-資料)。數值欄由七個十進位字元組成；無資料以 `-------` 表示。校驗碼為 49 個欄位字元的 ASCII 位元組 XOR。

| 欄位 | 資料內容 | 編碼方式 |
| --- | --- | --- |
| 1 | CPU 使用率 | 百分比的 10 倍，例如 `0000123` 表示 12.3% |
| 2 | CPU 速度 | GHz 的 100 倍，例如 `0000345` 表示 3.45 GHz |
| 3 | CPU 溫度 | 攝氏溫度的 10 倍，例如 `0000521` 表示 52.1 °C |
| 4 | 行程數 | 七位十進位數 |
| 5 | 執行緒數 | 七位十進位數 |
| 6 | 控制代碼數 | 七位十進位數 |
| 7 | 運作時間 | `dHHMMSS`，例如 `1020304` 表示 1 天 2 小時 3 分 4 秒 |

解析狀態依序是 `WAIT_START → PAYLOAD → CHECK_HIGH → CHECK_LOW → END_FRAME → WAIT_START`。收到 `@` 時重新開始一個資料框；資料先寫入暫存區，只有格式、校驗碼及結尾 `#` 正確時，才更新顯示用資料。資料格式錯誤、字元間隔超過 50 ms，或超過 10 秒沒有有效資料框時，相關顯示失效並顯示 `Eor`。

R17 選下一項，U4 選上一項，兩端循環；進入模式時預設第一項。按鈕先經兩級同步，穩定約 10 ms 後才輸出單週期按下脈衝。

## ADC Monitor 取樣與傳送原理

[adc_monitor.v](adc_monitor.v) 中的 `adc_vaux1` 使用 FPGA 內部 XADC 讀取 VAUX1，取回 12 位元樣本 `sample`（0～4095）。轉換資料有效時：

1. `adc_monitor` 將樣本轉為三個大寫十六進位 ASCII 字元。
2. 對這三個字元的 ASCII 位元組做 XOR，轉為兩個十六進位 ASCII 校驗字元。
3. 組成 `@` + 三位數值 + 兩位校驗碼 + `#`，約每 0.1 秒透過 UART 送出一個資料框。
4. LED0～LED7 分別在樣本值達到 1、513、1025、1537、2049、2561、3073、3585 時亮起。

例如 `@12330#` 表示 ADC 值為 `0x123`，校驗碼為 `0x30`。`C12`、`B12` 分別為 VAUX1 正、負輸入；接線前須確認開發板電路及電壓限制。此設定的單極差動轉換範圍為 0～1 V。

[adc_spectrum.v](adc_spectrum.v) 只在 ADC Monitor 模式收集資料，並使用每次 XADC 轉換產生的單週期 `sample_strobe`，不把維持有效的 `valid` 電平重複當成新樣本。每 1 ms 收集一點，累積 64 點後保留原始樣本供時域圖使用，另扣除該框平均值後執行 64 點 radix-2 FFT。VGA 上圖顯示 0～63 ms、0～4095 ADC count；下圖顯示第 1～32 頻率格（15.625～500 Hz）的近似幅度。兩圖使用同一資料框，並約每 64 ms 同步更新；FFT 計算期間仍保留 UART 與 LED 監看。

## Game1 實作原理

[game1_tetris.v](game1_tetris.v) 以 140 個位元保存 10 × 14 棋盤，並以 16 個位元表示目前的 4 × 4 方塊。移動及旋轉前檢查邊界與既有方塊，落地後寫入棋盤；預設每秒自動下降一次。

```text
PLAY ──直接落下──> DROP
  │                 │
  └──無法下降───────┴──> LOCK ↔ LOCK_WRITE
                            │ 16 格處理完成
                            ▼
                       CHECK_ROWS ──有滿列──> FLASH
                            │                   │
                            └───────┬───────────┘
                                    ▼
                                  CLEAR ──> SPAWN ──> PLAY
```

| 狀態 | 功能 |
| --- | --- |
| `PLAY` | 接收移動、旋轉、直接落下及自動下降 |
| `DROP` | 持續嘗試向下移動直到碰撞 |
| `LOCK`、`LOCK_WRITE` | 計算棋盤位置並逐格寫入方塊 |
| `CHECK_ROWS` | 檢查是否有滿列 |
| `FLASH` | 滿列交替顯示／隱藏，總共兩秒 |
| `CLEAR` | 消除滿列、上方資料下移並計分 |
| `SPAWN` | 產生下一個方塊；空間不足時結束遊戲 |

開始／暫停及遊戲結束由 `running`、`game_over` 旗標配合處理，並非另外的上述狀態。畫面由 [game1_display.v](game1_display.v) 繪製。

## Game2 實作原理

[game2_pacman.v](game2_pacman.v) 以 21 × 21 格迷宮保存道路、牆壁及豆子。進入遊戲或重新開始時逐格初始化；角色初始靜止，收到方向按鈕後，約每 0.18 秒移動一格。方向可預先緩存，無法轉彎時先嘗試沿原方向移動。

```text
INIT ──> READY ──計時到──> PLAYER_READ → PLAYER_WAIT → PLAYER_CHECK
                                                        │
                         新方向可走 ────────────────────┤
                         新方向受阻 ──> FALLBACK_READ → FALLBACK_WAIT
                                              → FALLBACK_CHECK
                                                        │
                                     可以移動 ──> PLAYER_COMMIT
                                                        │
                                     遊戲繼續 ──────────┤
                                     兩方向都受阻 ──────┤
                                                        ▼
                               GHOST_READ → GHOST_WAIT → GHOST_CHECK
                                    │       └─三隻巡邏鬼─┘
                                    └──────→ AI_WAIT → AI_CHECK → AI_COMMIT
                                                    └─追蹤鬼─┘
                                                        │
                                                        ▼
                                                      READY
```

碰撞會依特殊豆與復活保護的狀態判斷；危險碰撞扣一條生命並返回出生點，扣到零才結束。復活後等待方向輸入，之後提供 2 秒保護；豆子與幽靈狀態保留，特殊效果則清除。

| 狀態 | 功能 |
| --- | --- |
| `INIT` | 初始化 441 格迷宮 |
| `READY` | 等待遊戲開始、移動計時，或停留在勝負結果 |
| `PLAYER_READ`、`PLAYER_WAIT`、`PLAYER_CHECK` | 計算欲移動位置，等待並檢查同步地圖記憶體的資料 |
| `FALLBACK_READ`、`FALLBACK_WAIT`、`FALLBACK_CHECK` | 新方向受阻時，嘗試原方向 |
| `PLAYER_COMMIT` | 更新玩家位置、吃豆計數及碰鬼／勝利判斷 |
| `GHOST_READ`、`GHOST_WAIT`、`GHOST_CHECK` | 依序處理存活幽靈；前三隻碰牆時反向 |
| `AI_WAIT`、`AI_CHECK`、`AI_COMMIT` | 第四隻依序檢查四個方向，選擇朝目標前進的可行方向 |

第四隻幽靈的目標為玩家兩次成功移動前的位置；每 5 秒改以出生點為目標，持續 3 個移動動作。選方向時優先避免立即掉頭，再比較與目標的曼哈頓距離；距離相同時以偽隨機順序決定，因此不是保證最短路徑的尋路。到達目標時原地等待。

地圖原本的四顆大豆換成兩顆幽靈豆與兩顆無敵豆，另外兩顆普通豆換成緩速豆，仍計入 151 顆總數。效果各維持 5 秒，後吃的取代先前效果：幽靈豆提供碰撞保護，無敵豆使碰到的幽靈在本局消失，緩速豆則讓所有存活幽靈每四次移動時機才行動一次。緩速不影響玩家移動、碰撞規則或追蹤鬼的 5 秒返回計時；返回的三個動作仍須等到幽靈行動時才執行。計時使用 100 MHz 系統時脈；效果、幽靈及移動歷史皆在重新開始時重設。

`started`、`game_over`、`won` 是遊戲狀態旗標，而不是上表以外的 FSM 狀態。收集 151 顆豆子獲勝，勝負後可按 R15 重新初始化。遊戲畫面由 [game2_display.v](game2_display.v) 根據地圖與角色座標繪製。

畫面上方以 `151 - eaten` 顯示剩餘豆數，並顯示目前道具名稱及倒數秒數。倒數直接使用遊戲邏輯中既有的效果計時器，效果持續期間依序顯示 5 至 1 秒，沒有道具時顯示 0。
畫面右側以愛心顯示剩餘生命，復活保護期間角色閃爍；玩家移入幽靈所在格而扣命時不消耗該格豆子，以保留豆數與地圖一致。

## VGA 輸出原理

[vga_standby.v](vga_standby.v) 由 100 MHz 時脈每四個週期產生一次像素更新，輸出 640 × 480 可視區域及 VGA 同步訊號。頂層依 `mode` 在 DVD 待機、ADC 頻譜、Game1、Game2 畫素間選擇；DVD 位置在畫面更新邊界調整，撞邊後反向並換色。

## 主要模組

| 模組 | 用途 |
| --- | --- |
| [uart_demo.v](uart_demo.v) | 頂層、模式切換與 LED／七段效果控制 |
| [rx_top.v](rx_top.v) | UART 接收 |
| [cpu_monitor.v](cpu_monitor.v) | CPU 資料解析、顯示選擇與按鈕消抖 |
| [adc_monitor.v](adc_monitor.v) | XADC 取樣、UART 傳送與 LED 級距 |
| [adc_spectrum.v](adc_spectrum.v) | XADC 新樣本緩衝、去平均值與 64 點 FFT |
| [game1_tetris.v](game1_tetris.v)、[game1_display.v](game1_display.v) | 俄羅斯方塊邏輯與繪圖 |
| [game2_pacman.v](game2_pacman.v)、[game2_display.v](game2_display.v) | 吃豆人邏輯與繪圖 |
| [vga_standby.v](vga_standby.v) | VGA 時序、DVD 待機、遊戲與 ADC 頻譜畫面輸出 |
| [Seg_Display.v](Seg_Display.v) | 七段顯示器掃描及顯示效果 |

實際硬體腳位以 [EGo1.xdc](EGo1.xdc) 與開發板文件為準。
