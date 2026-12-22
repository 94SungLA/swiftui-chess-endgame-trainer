# AGENTS.md — Chess Endgame Trainer

## Mission
自主實作、測試並修正完整的原生 iOS 殘局訓練器。優先交付可操作且正確的 App，非僅 UI 或計畫。

## Repository workflow
- 開始先檢查 git status、現有檔案、既有 .xcodeproj/.xcworkspace、schema、tests、Xcode 版本及 simulators。讀取 repo 內其他適用 AGENTS.md。
- 不破壞既有工作；先測試既有引擎並沿用可用功能。發現不一致先記錄決策。
- 若空 repo，建立真實可開啟的 Xcode project、共享 scheme、app target、unit test target；UI test target 在可用時建立。避免需要使用者安裝專案生成工具才能開啟。
- 使用小而可驗證的增量；每階段更新 PROGRESS.md（已做、測試命令、結果、阻塞與下一步）。
- 有 git 時可做本地 commit（無需 push），不要改寫歷史或混入既有未提交的其他工作；無 git 不影響開發。
- 禁止假造測試通過、求解結果、數據或截圖。僅有 Swift typecheck 不等同於 Xcode build，僅有 build 不等同於 simulator 驗證。
- 未經指定不得上傳 repo、公開發布、使用私人帳號憑證、購買 API、刪除使用者檔案。遇到需真人處理的 provisioning / 登入再詢問。
- 不要在 P0 未完成時優先做動畫、Widget、第三方整合。無法完成 P1 的功能要清楚列出，未做不可顯示為已完成。
- 用英文命名程式碼、繁體中文呈現主要 UI（棋步可採代數記法）；可選系統語系支援。
- 使用現有系統 frameworks 優先；新增依賴前檢查必要性、維護性、授權，列在 THIRD_PARTY_NOTICES.md。
- 不複製競品介面、標誌、聲音或素材。棋子優先使用自行實作的簡潔向量／原生字形，需可靠顯示。
- 以使用者輸入觸發行為；所有控制項必須真實運作，無功能按鈕不呈現。

## Definition of done
- PRD P0 的每一點實作與測試完畢，P1 盡可能全做，P2 不阻礙主流程。
- 至少一次在可用 iPhone Simulator 上無簽章方式 build 與跑測試；明列環境不足所致未驗證項目。
- 認真檢查實際畫面（小螢幕、正常與大字體、深淺色），修好裁切、偏位、不可點和狀態錯誤。
- 交付 README.md、PROGRESS.md、TEST_REPORT.md、DEMO.md、THIRD_PARTY_NOTICES.md（無第三方亦註明）及可取得的 Screenshots/。
