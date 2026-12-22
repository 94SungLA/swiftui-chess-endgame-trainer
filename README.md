# 殘局研究室 · Chess Endgame Trainer

用 iPhone 練習如何把子力優勢轉成將死。原生 SwiftUI。練習紀錄與棋規求解保存在裝置上，第一次開啟即可從王車一步將死題開始。

## 執行

1. 開啟 `ChessEndgameTrainer.xcodeproj`。
2. 選擇共享的 `ChessEndgameTrainer` scheme 與 iPhone 模擬器，按下 Run。
3. 若要安裝到自己的 iPhone，在 Xcode 為 app target 選擇自己的簽章團隊。最低部署目標為 iOS 17。

執行一般驗收測試可先用 `xcrun simctl list devices available` 找到要使用的裝置，再將名稱填入：

```sh
xcodebuild -project ChessEndgameTrainer.xcodeproj -scheme ChessEndgameTrainer \
  -destination 'platform=iOS Simulator,name=iPhone 17 Pro,OS=26.4' \
  -parallel-testing-enabled NO -derivedDataPath .build/DerivedData \
  -skip-testing:ChessEndgameTrainerUITests/TrainerUITests/testDarkLargeTextLayout \
  -skip-testing:ChessEndgameTrainerUITests/CourseDemoTests/testRecordGeminiAndLanguages \
  CODE_SIGNING_ALLOWED=NO ONLY_ACTIVE_ARCH=YES test
```

## 課程功能

| 第 261 題要求 | 專案功能 |
| --- | --- |
| AI | 點棋盤下方的 Gemini 講解，由本機引擎核對走法，再請 Gemini 解說 |
| 登入 | Google 帳號登入、工作階段恢復與登出。訪客仍可離線練習 |
| SwiftData | 依 Google 帳號或訪客保存本機練習紀錄 |
| TipKit | 首次落子的操作說明 |
| 第三方 SPM | Google Sign-In 與 Identified Collections |
| 多語言 | 設定中切換繁體中文、英文或跟隨系統 |
| 特色功能 | Swift Charts 練習統計、離線查表及 FEN 棋盤編輯 |

### 設定 Gemini

在「設定 → Gemini 棋局教練」儲存自己的 Gemini API 金鑰。練習時點棋盤下方的「用 Gemini 講解」。App 會傳送當前棋局、已驗證走法與語言偏好給 Google。金鑰保存在裝置鑰匙圈，能在設定中移除。題庫、棋規、提示和電腦應手可離線使用。

### Google OAuth

設定中的「登入 Google 帳戶」會開啟 Google 授權頁。Google 帳號的練習紀錄與訪客分開保存在此裝置。課堂版的公開 iOS OAuth Client ID 與回呼 scheme 位於 `Configuration/GoogleSignIn.xcconfig`，專案 Bundle ID 為 `tw.edu.swiftui.chessendgametrainer`。使用自己的 Google Cloud 專案時，可以在應用程式相同 Bundle ID 下建立 iOS OAuth Client，將 Client ID 與反向 scheme 寫入同目錄的 `GoogleSignIn.local.xcconfig`。若 OAuth 應用程式位於測試模式，Google 登入者需列在該專案的測試使用者名單。

## 功能

- **題庫。** 王車、王后各五題，王兵三題，雙象兩題。四題的將死步數經求解表及小深度完整回放交叉驗證。
- **練習。** 點選或拖曳棋子，查看合法格、吃子、上一步與將軍。提示會標記起訖格，並可用按鈕採用走法。悔棋會撤回上一個玩家回合和該回合的 AI 應手，提示次數保留。
- **首次教學。** TipKit 說明選取棋子與落子方式，第一次有效落子後收起教學。
- **續局與挑戰。** 離開可保存一局未完成棋局，更換題目會先顯示確認。限步以玩家步數計算，有 30、60、120 秒限時選項，App 進背景時停表。
- **自訂。** 支援受訓練子型的棋盤編輯、行棋方、FEN 匯入和分享匯出。棋規層有六種棋子、四種升變、易位與過路兵。棋譜提供長代數記法及逐步回看。
- **紀錄。** 已完成的每局用唯一 ID 寫入 SwiftData，以 Swift Charts 繪製近七日次數。統計含成功率、成功局平均步數、最佳成績、每題紀錄和課程篩選。
- **設定。** 跟隨系統、深色或淺色，切換觸覺與預設棋盤視角。清除已完成紀錄需再次確認。

## 專案結構與規則範圍

| 路徑 | 用途 |
| --- | --- |
| `Domain/` | 值型別棋局、攻擊判斷、合法走法與終局 |
| `Engine/` | 三子回溯表、背景求解、限時搜尋與合法備援 |
| `Data/` | FEN、題庫、SwiftData 成績及原子寫入的續局快照 |
| `Features/` | 題庫、練習、自訂盤面、成績、統計與設定 |
| `Scripts/` | 本地求解表生成器及 SHA-256 檢查值 |

三次重複與 100 個半步未移兵、未吃子會在教學模式自動判和。將死優先。FEN 能檢查當下規則約束，無法重建匯入前棋步或驗證完整歷史。

王車、王后、王兵使用有版本的離線最短將死回溯表，距離單位為半步。表未納入歷史和棋規則。練習只有在起始局面可安全顯示距離時才標示最短將死，其他情況顯示建議。雙象教學是已驗證的角落收束題，任意合法雙象盤面使用有限搜尋，無全域最優保證。自訂練習限雙王、王車、王后、王兵、異色雙象；完整規則引擎未做成通用對局模式。進階 Widget、每日挑戰與 iCloud 同步未實作。

截圖見 [Screenshots](Screenshots/)。驗證命令、實測結果與未驗證項目見 [TEST_REPORT.md](TEST_REPORT.md)。
