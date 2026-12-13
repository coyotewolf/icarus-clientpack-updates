# ICARUS Manager 繁中客戶端管理器

[下載 Windows x64 管理器](https://github.com/coyotewolf/icarus-clientpack-updates/releases/download/manager-v1.0.0/ICARUS-Manager-Setup.exe) · [版本說明與校驗碼](https://github.com/coyotewolf/icarus-clientpack-updates/releases/tag/manager-v1.0.0)

**模組包 1.4.0 限 ICARUS Week 261 / 3.0.39.161024。** 管理器可以獨立安裝。新版遊戲請勿手動覆蓋舊包或繞過資料驗證。管理器只核對本機檔案，請另行確認專服版本。萊卡裝備修正需伺服器配合，多人功能仍待完整驗證。

## 開始使用

1. 下載 ICARUS-Manager-Setup.exe 並核對 SHA256SUMS.txt。這是試用版本，尚無 Windows Authenticode 簽章。安裝到目前使用者的 LocalAppData，之後可從「開始」搜尋 ICARUS Manager。
2. 管理器會自動尋找 Steam 遊戲位置。找不到才需手選，多份可選擇。請先備份並關閉遊戲。只有符合 Week 261 時才選「安裝 Week 261」，可直接下載或選取本頁 Release 的原始 ZIP。請勿自行解壓覆蓋。安裝會把地圖鍵設成 N，既有相衝突的按鍵會阻止安裝。繁中補充是機翻校訂草稿。
3. 從管理器啟動遊戲即可檢查模組更新。要從 Steam 按開始時也檢查，先備份原啟動選項，按「複製 Steam 選項」後貼到 Steam → ICARUS → 內容 → 一般 → 啟動選項。原本 -dx12 等一般參數可放在 %command% 後方。有其他啟動器時請勿重複加入 %command%。
4. 管理器開啟時自動檢查版本，也可按「檢查更新」。管理器新版需關閉遊戲與管理器，再從發布頁下載安裝。模組包則在透過管理器啟動遊戲時自動核對版本及修訂。只有符合起始版本、遊戲資料雜湊及作者簽章的增量更新才會套用。離線或有目標檔衝突時略過，無法安全回復則暫停啟動。

## 遊戲中監測

預設關閉。關閉遊戲後可選擇安裝 CoyoteFrame 元件，需要相符的 UE4SS。首次安裝後再啟動遊戲，保持管理器開啟，以 Ctrl + Alt + F10 或介面按鈕啟停。數字顯示在管理器視窗，可切換到視窗查看。幀率為引擎更新頻率，包含本次平均、最長幀以及超過 50 ms 的幀數，不含插幀。未裝元件時只顯示遊戲 CPU 與工作集記憶體。資料只在本機記憶體中處理。

## 移除與還原

1. 關閉遊戲，先還原 Steam 原有啟動選項。若仍指向已刪除的管理器，遊戲可能無法啟動。
2. 「移除模組包」會預覽還原清單，再依最近一次安裝紀錄還原備份。先前已有模組時可能回到舊版。已改動的檔案、部分共用元件或缺乏可信紀錄的按鍵設定會保留。請閱讀提示，舊安裝若多次疊加，請逐次核對，並非一鍵回到純淨遊戲。
3. 可以從開始功能表搜尋「ICARUS Manager 解除安裝」，或使用 Windows 設定 → 應用程式 → 已安裝的應用程式。可以選擇保留模組。若管理器已開啟，先關閉另一個視窗。備份保留在遊戲目錄 IcarusModBackups，啟動紀錄位於 %LOCALAPPDATA%\IcarusClientPack\last.log。

[管理器版本](manager.json) · [模組包版本](latest.json) · 未要求 GitHub 登入，不上傳個人遊戲資料。非官方工具。
