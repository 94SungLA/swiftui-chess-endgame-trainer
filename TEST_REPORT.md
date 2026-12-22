# 驗證報告

## 環境

- macOS 27.0.1 (26A434)，Apple Silicon。Xcode 27.2 (27B52)，Apple Swift 6.4.2。
- 原生 iOS 17+ 專案。操作驗證使用 iOS 26.4 的 iPhone 17 Pro 與 iPhone 17e 模擬器。
- 使用共享 `ChessEndgameTrainer` scheme，無簽章建置。UI 測試各自使用獨立的持久化資料庫與續局檔。

## 可重現的棋規與求解驗證

```sh
sh Scripts/generate-tables.sh
sh Scripts/verify-catalog.sh
(cd ChessEndgameTrainer/Resources && shasum -a 256 -c ../../Scripts/tables.sha256)
```

| 離線表 | 合法局面 | 強制勝局 | 最長將死距離 |
| --- | ---: | ---: | ---: |
| 王車 KRK | 399,112 | 376,868 | 32 半步 |
| 王后 KQK | 368,452 | 345,404 | 20 半步 |
| 王兵 KPK | 331,352 | 222,564 | 56 半步 |

產生器對每張表的 524,288 個索引檢查 Bellman 一致性。另用通用棋規引擎抽樣交叉比對，引擎回放 15 題都走到合法將死。原始題庫的王車與王后各含一步、兩步題，使用窮舉檢查可達成且不存在更短解。三張表的 SHA-256 皆核對通過。

## 自動化覆蓋

- **棋規。** FEN 格數、時鐘、非法王位置、雙向座標、阻擋、解將、吃子、三次重複、50 回合、將死優先、逼和與不足子力。額外檢查四種升變、易位途中受攻阻擋、曾移動或被吃的車移除易位權，以及被釘住的過路兵。標準開局 perft 至三層為 20／400／8,902。
- **求解。** 合法返回值、黑方重子映射、重複情形不顯示可執行提示、時間上限合法備援。表迴推不含實際和棋歷史。
- **練習狀態。** AI 回應前後悔棋、舊非同步回應防護、提示防重複、已結束局面不改動、勝和失敗成績、SwiftData 唯一性、存讀草稿、停表、超時與重來。
- **畫面。** 使用逐格可存取名稱與狀態直接操作。成果圖是 XCUITest 從實際 App 擷取的原始 PNG。

## 已知限制

- 未在實體 iPhone 或 iOS 17 runtime 測試，沒有實機延遲數字。
- 已透過 XCTest 核對棋盤格的可存取文字、合法格狀態。未使用 VoiceOver 實際語音朗讀或手動核對觸覺，亦未以系統層手動切換後驗證 Reduce Motion 的視覺差異。
- SwiftData 開啟失敗會提示並保留檔案。目前為第一版 schema，未做跨版本升級測試。草稿為版本 1 的 Codable 快照，無效檔案再次寫入前備份。
- 雙象只提供已回放確認的角落教學。任意雙象盤面有限時搜尋和合法備援，無精確距離。

## 操作測試分機型

```sh
xcodebuild -project ChessEndgameTrainer.xcodeproj -scheme ChessEndgameTrainer \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4' \
  -derivedDataPath .build/DerivedData -parallel-testing-enabled NO \
  -skip-testing:ChessEndgameTrainerUITests/TrainerUITests/testDarkLargeTextLayout \
  CODE_SIGNING_ALLOWED=NO test

xcrun simctl ui <iPhone-17e-UUID> appearance dark
xcrun simctl ui <iPhone-17e-UUID> content_size accessibility-extra-extra-extra-large
xcodebuild -project ChessEndgameTrainer.xcodeproj -scheme ChessEndgameTrainer \
  -destination 'platform=iOS Simulator,name=iPhone 17e,OS=26.4' \
  -derivedDataPath .build/SmallData -parallel-testing-enabled NO \
  -only-testing:ChessEndgameTrainerUITests/TrainerUITests/testDarkLargeTextLayout \
  CODE_SIGNING_ALLOWED=NO test
```

## 效能

iPhone 17 Pro 模擬器 Debug 建置，對王車兩步題的一個黑方應手，以 `ContinuousClock` 量測。冷查詢（包含開啟表資源）約 0.32 毫秒，之後 15 次平均 1.54 毫秒、最大 22.58 毫秒。這是求解服務計算與讀表時間，不含畫面更新。無表局面使用 220 毫秒搜尋預算，以間隔節點檢查時間和取消，逾時保留已完成搜尋結果或選擇合法備援。

## 建置及大字級已確認

- `xcodebuild -list` 列出 3 個 targets 與共享 scheme。Debug 與 Release 無簽章建置成功，Release 包含三張求解表及 App 圖示，最低部署 17.0。
- iPhone 17e 深色、最大輔助字級，`testDarkLargeTextLayout` 通過。首頁可開局，練習可捲至提示並高亮。視覺檢查發現的大字級橫排擠壓及座標裁切已修正。
- iPhone 17 Pro 最終回歸 17 項單元測試、3 項 UI 測試皆通過。UI 通過 AI 應手、棋譜、悔棋、翻轉、重來、續局，及一步將死、統計、重啟持久化、清除取消與確認。另外走完王兵四種升變選單、拒絕非法 FEN、匯入王車範例、確認替換舊草稿，最後拖曳 b1 白車至 a1 並顯示將死結果。合計兩種裝置共通過 21 項測試。

## 第 261 題補充版

- iPhone 17 Pro 無簽章測試建置成功。17 項單元及 4 項 UI 回歸測試通過，包含 `testFirstMoveTip`，確認第一次落子後提示消失，重新進入練習也不重複顯示。
- 獨立執行 `testRecordCourseDemo` 通過，從首頁走完提示、一步將死、對手應手、悔棋與練習統計，並擷取模擬器實錄。
- 七張實際截圖收於 [Screenshots](Screenshots/README.md)。P0 和 P1 各項核對見 [ACCEPTANCE.md](ACCEPTANCE.md)。

## 1.1 課程功能驗證

- iOS 26.4、Apple Silicon。Xcode 無簽章建置成功，並解析 Google Sign-In 10.1.0、Identified Collections 1.1.1 及其傳遞套件。
- iPhone 17e 通過 17 項單元和 5 項 UI 回歸測試，包含既有棋規與操作、TipKit、英語練習、英語將死結果和 SwiftData 統計。
- iPhone 17 Pro 通過兩項獨立 UI 測試。Gemini 真實 API 回傳繁體中文局面講解，並拍攝中英文畫面。Google 官方授權頁成功載入。使用既有 Google 帳號完成授權，CLI 核對本機帳號資料區。XCTest 驗證重啟恢復登入、登出回訪客，以及登出後重啟仍維持訪客。
- `Scripts/verify-catalog.sh` 完整核對 15 題並重放至將死。

- 更新 Gemini 入口後，iPhone 17 Pro 驗證經由設定儲存鑰匙圈金鑰、重啟後讀取、從棋盤下方直接請求講解、收到真實回覆，以及移除測試金鑰。
