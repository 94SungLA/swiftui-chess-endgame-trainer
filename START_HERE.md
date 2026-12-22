# Chess Endgame Trainer — Codex 開發入口

此資料夾是「產品與開發規格」，不是已完成的 Xcode 專案。目標是交付可於 iPhone 模擬器與實機執行、可離線使用的原生 SwiftUI 期末作品。

## 如何交給 Codex
1. 解壓縮，把資料夾內的文件放進原本 iOS 專案的根目錄；若是新專案，把整個資料夾當作 repo 根目錄。
2. 若原本有 AGENTS.md，保留舊檔，先請 Codex 合併規範再開始，勿直接覆寫。
3. 在有 Xcode 的 Mac 上用 Codex 開啟該目錄，貼上下方指令（或直接讀 CODEX_PROMPT.txt）。
4. 允許 Codex 執行本地開發、編譯與模擬器測試；需要帳號、簽章、外部服務、公開發布或付費時才另外決定。

建議環境：M4 MacBook Air、macOS、已安裝 Xcode 與至少一個 iPhone Simulator runtime。最低部署目標暫定 iOS 17；若既有專案或課程指定版本不同，以實際限制為準。

## 文件閱讀順序
- AGENTS.md：持續生效的工作準則。
- PRD.md：需求、優先順序及功能驗收。
- DESIGN.md：設計系統與各頁規格。
- ARCHITECTURE.md：資料、引擎、演算法、專案結構。
- TASKS.md：實作關卡、停止條件、自動化測試。
- ACCEPTANCE.md：可勾選驗收清單與棋局 fixtures。
- CODEX_PROMPT.txt：可直接貼給 Codex 的啟動指令。

## 最重要的技術決策
原生、離線、無付費 API。不將 Stockfish 設為必須依賴，先以自製 Swift 棋局邏輯與小型殘局求解器完成可靠的王車／王后教學；後續擴充其他殘局與泛用 AI。這避免把期末交付卡在外部引擎、授權或跨語言建置。若資源充足，擴充為完整棋規與可重用求解服務。

所有範例局面與介面設計皆為本規格自行描述；不要複製商業西洋棋 App 的介面或資產。
