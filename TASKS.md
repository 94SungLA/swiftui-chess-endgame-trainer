# Implementation plan
每個里程碑都應更新 PROGRESS.md，包含真實測試輸出摘要與未驗證項目。順序不可因裝飾性功能任意打亂，可自行拆子任務。

## M0 Audit / setup
- [ ] 檢查現有 git/source、專案、Swift 與 Xcode toolchain。
- [ ] 檢查 xcodebuild -list、xcrun simctl list devices available；選可用 iPhone runtime。
- [ ] 確保可直接開啟 .xcodeproj/.xcworkspace，有 app / unit tests 與 shared scheme。
- [ ] 記錄既有功能、改造策略、部署版本。新專案先完成 minimal build。
Gate：可實際編譯（無 Mac 時記錄，繼續可測的純 Swift）。

## M1 Domain and engine (P0)
- [ ] Domain model、FEN 驗證與 legal moves。
- [ ] checkmate, stalemate, insufficient material, draw thresholds。
- [ ] KRK/KQK solver、AI defense、hint analysis；回放驗證 fixtures。
- [ ] 至少 10 個經驗證的原創題目，兩類各至少 5 個。
Gate：棋規 unit tests、所有題目可解析且受支援，求解器結果合法，不保證的結果不得標為最優。

## M2 Vertical slice (P0)
- [ ] 首頁 → KRK 題 → 遊玩 → 提示 → AI → 結果 → 紀錄完整流程。
- [ ] 棋盤 UI/coordinate selection/last move/check indicators。
- [ ] PracticeViewModel undo, restart, leave, cancellation、session revision、resume snapshot。
- [ ] 真實持久化及 duplicate prevention。
Gate：至少 1 題可從首頁完成，結果成功保存，AI 非阻塞。

## M3 P0 finish and visual quality
- [ ] 完整題庫、KQK 訓練、統計、設定、空狀態。
- [ ] 深淺色、VoiceOver labels、Reduce Motion、Dynamic Type、錯誤處理。
- [ ] 驗證恢復未完成練習；清除紀錄有確認且不影響題庫。
Gate：ACCEPTANCE.md 的 P0 項目全部通過或如實列出阻擋。

## M4 P1
- [ ] 完整棋規（先測再開放額外子型）、王兵/雙象題目。
- [ ] 擴充受驗證的自訂盤面與 FEN editor、挑戰、棋譜回看、細部統計。
- [ ] 需要時強化 solver，測試耗時與有效性。
Gate：P1 各項有實測，未完成的 UI 路徑不要開放。

## M5 Polish and delivery
- [ ] 核對棋盤方向、小 iPhone 和一般 iPhone、大字體、深色/淺色。
- [ ] 使用 simulator 實際操作流程與截圖。若有 UI test，覆蓋主要流程。
- [ ] clean build/test 後整理 README.md、TEST_REPORT.md、DEMO.md、Screenshots/、THIRD_PARTY_NOTICES.md。
- [ ] 可選 P2；完成後再跑 regression，避免破壞主功能。
Gate：按 ACCEPTANCE.md 驗收。

## 建議 commands（先發現實際名稱）
```sh
xcodebuild -list -project ChessEndgameTrainer.xcodeproj
xcrun simctl list devices available
xcodebuild -project ChessEndgameTrainer.xcodeproj -scheme ChessEndgameTrainer \
  -destination 'platform=iOS Simulator,id=<actual simulator UUID>' \
  -derivedDataPath .build/DerivedData CODE_SIGNING_ALLOWED=NO build
xcodebuild -project ChessEndgameTrainer.xcodeproj -scheme ChessEndgameTrainer \
  -destination 'platform=iOS Simulator,id=<actual simulator UUID>' \
  -derivedDataPath .build/DerivedData -resultBundlePath <unique-path>.xcresult \
  CODE_SIGNING_ALLOWED=NO test
```
如果是 workspace、scheme 不同或工具版本不同，以實際觀測調整。不得照抄 UUID placeholder 執行。不要只執行 build 就宣稱測試成功。可依機器資源限制序列測試。
