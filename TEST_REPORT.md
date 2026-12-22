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
