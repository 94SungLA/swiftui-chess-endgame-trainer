# 技術架構
原生 SwiftUI + SwiftData + Foundation + Swift Charts。暫定 iOS 17+，依課堂或現有 project 約束調整。採 Swift 及可用工具鏈；不為最新工具版本盲升現有 project。

## 分層及專案建議
```
ChessEndgameTrainer.xcodeproj
ChessEndgameTrainer/
  App/                 App entry, root navigation, app settings
  Domain/              Square, Piece, Position, Move, Result, RuleEngine
  Engine/              LegalMoveGenerator, Evaluator, Solver, EngineProtocol
  Features/
    Home/
    Library/
    Practice/          PracticeView, BoardView, PracticeViewModel
    Results/
    Statistics/
    Settings/
  Data/                LessonCatalog, FENCodec, AttemptRepository, SwiftData models
  DesignSystem/        color tokens, reusable views, chess piece rendering
  Resources/           bundled JSON lessons and optional generated solver data
ChessEndgameTrainerTests/
ChessEndgameTrainerUITests/
Scripts/               optional deterministic fixture/table generator and check
```
實際名稱可沿用既有專案。棋規 Domain/Engine 不依賴 SwiftUI 或 SwiftData；使用純 value types。UI 與持久化存取在適合的 actor 上執行。

## Domain model
- Color: white/black. PieceKind: king, queen, rook, bishop, knight, pawn.
- Square: file/rank 0...7, a1 = (0,0)，index = rank*8+file。畫面位置另做純函式轉換。
- Piece: kind, color。
- Position: 64 格、sideToMove、halfmoveClock、fullmoveNumber；P1 castling rights、enPassantTarget。記錄足以重建的歷史以判定重複。
- Move: from/to、promotion（optional）；特殊走法需有 flags 或由 position 推導。
- Result: ongoing / checkmate(winner) / stalemate / draw(reason) / challengeFailed(reason)；挑戰失敗屬練習層，不是棋規上的終局。
- Lesson: id、title、category、difficulty、initialFEN、objective、instruction、optional verifiedLimit。唯一 stable id。
- Attempt: UUID, lessonID optional, mode, initialFEN, result, playerMoves, hintCount, elapsedSeconds, startedAt, finishedAt, moveList, optional solverStatus；版本遷移有明確策略。
- DraftSession: position/history、lesson、counts、elapsedActiveTime；選用獨立小型 Codable snapshot 原子儲存；草稿不計入統計。
- AppSettings: preferredTheme, hapticsEnabled, boardOrientation；可用 AppStorage。

## 規則與正確性
1. pseudo-legal 產生後，逐步 apply 並拒絕己王被攻擊的結果；攻擊圖與合法走法分開。
2. 終局優先檢查 checkmate/stalemate，再檢查不足子力（至少 K vs K）、重複及 halfmoveClock；在教學模式三次重複/100 halfmoves 自動判和，說明與正式規則的差異。
3. FEN parse/serialize round trip；檢查 rank/file 數、棋子字元、side、雙王數、相鄰王、非行棋方不應被將軍、時鐘值、受支援的子型；P1 再驗證易位/過路兵狀態。
4. AI、提示及真人移動均走同一條合法規則路徑。永遠禁止吃王。終局 no-op。
5. board orientation 只映射 displayRow/displayColumn；不修改 position。
6. 可測試的時鐘與 deterministic tie-break；所有持久化寫入需避免重複 attemptID。

## Solver：實作可靠性優先
公開介面例如 protocol EndgameEngine { func recommendMove(position: Position, goal: Goal) async throws -> Analysis }。Analysis 含 move、可證明的 outcome/distance 或 unknown、explanation 與分析狀態。

P0 策略：
- 先驗證現有 Swift 引擎。對 KRK/KQK 可靠做法為小型 retrograde analysis：以合法三子狀態及 sideToMove 為節點，終局將死為勝方 win、重子被吃/逼和為 draw；勝方任一合法 win child 可提升為 win，守方只有所有合法 children 都是 win 才可提升為 win；餘下可標 draw（若完整圖已求解）。若要計算距離，勝方取 min、守方取 max，按 distance 分層迴推。清楚標示 DTM 是 ply，UI 玩家步數另算。
- 直接實作索引可用 64³×2 side 的小型位置空間；排除重疊、非法王及不合法行棋狀態；白為重子方的 canonicalization 可以再反色映射；先求正確再最佳化。若使用離線 table 生成器，必須打包生成後資源、版本/校驗、生成腳本與 fixtures，不依賴網路；可採本地按需生成但量測 cold start。
- DTM table 若未納入 halfmove/repetition，不能保證含和棋歷史的最優；顯示為「基本局面最短將死（未計和棋歷史）」或在剩餘時鐘/重複狀態下退為建議。
- 降級策略：可用 bounded iterative deepening minimax/alpha-beta（mate score、mobility、王邊緣、己王接近、重子安全），只宣稱找到的合法建議。深度有限或 timeout 不代表 draw。所有 proof 必須輸出可由規則重放驗證的變例或經求解器一致性測試。
- AI 防守優先可逃成和局或延長將死；決策結果需屬於 legalMoves。超時選確定合法 fallback（例如安全且最大化活動格且固定 tie-break），標示未做完整分析。
- P1 王兵、雙象與更多子型：可沿用通用搜尋但核對實用性；若不能可靠引導與對弈，不開放課程。加入完整規則前勿以泛用引擎名義宣傳。
- 不用 LLM API 生成棋步；解說可用可測試的規則模板，如「減少黑王可用格」、「避免逼和」；理由需由移動前後合法局面推導，無證據時只顯示一般原理。

## Concurrency and session
- @MainActor PracticeViewModel：phase (.playerTurn, .thinking, .finished)、position、selection、history、hint、attemptID。
- Engine 運算在 actor/背景 task；不主執行緒跑長搜尋；每次以 immutable position snapshot + sessionID + revision 查核結果。
- restart/undo/leave 取消舊 task 並增加 revision；忽略 stale result；觸發 AI 時不得重複提交棋步。
- undo 一次撤回上一個已提交玩家回合（包含該次 AI 回應，如存在）。重算 board/phase/history；提示使用次數仍保留以免降低記錄；練習重開建立新的 attemptID。已完成 attempt 留存，不允許退回已存結果改寫。
- 計時採 monotonic elapsed active time，進背景暫停，避免系統時間更動造成負數。合理儲存草稿。
- SwiftData ModelContainer 錯誤需可見，不得 silent reset 使用者資料。測試用 in-memory repo，正式用持久化。

## Third-party
預設不採 Stockfish。其官方 repo 提供 GPLv3 授權及分發源碼要求說明：https://github.com/official-stockfish/Stockfish#terms-of-use 。若將來整合，先核實 iOS 建置、整個結合方式與分發模式下的授權責任，取得使用者決策；不得預設 App Store 分發已合規。不得為接 Stockfish 阻塞 P0。
