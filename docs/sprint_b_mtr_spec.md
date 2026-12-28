# DeadType: Kowloon Reborn — Sprint B 設計藍圖
## Stage 2：港鐵旺角血色月台＋失控列車車廂（MTR Mong Kok Blood Platform & Runaway Train）

> **文件版本**：v1.0（Sprint B 街機規格書）  
> **撰寫**：阿 Sam（Core Player & QA Tester • Kowloon Arcade Studio）  
> **目標平台**：Godot 4.3 Mobile Renderer（iPhone / iPad Xogot 60 FPS ＋ PC 鍵盤）  
> **延續劇情**：緊接 Stage 1《旺角霓虹雨夜窄巷》擊殺紅眼九龍屍王後，阿傑跟隨 HK-AMS 撤離訊號，衝入旺角站 E2 出口落月台，試圖截乘最後一班觀塘綫緊急疏散列車逃離九龍疫區。

---

## 1. 關卡定位與核心街機體驗

Stage 1 主打「狹窄橫巷＋90° 盲角轉彎」嘅幽閉壓迫感；**Stage 2** 要將節奏升級做經典《House of the Dead》＋《Typing of the Dead》高潮動作大片：

1. **空間三段式轉場**：站內大堂閘機 → 陡峭扶手電梯俯衝 → 旺角紅磚月台 → **跳上時速 80km/h 失控觀塘綫列車內部**！
2. **動態場景互動升級**：加入**滅火筒爆破（`FOAM`）**、**卡死月台幕門急救人質（`OPEN`）**、**失控列車進站極限跳車 QTE**、以及車廂內**吊環搖晃＋高速隧道頻閃**壓迫打字節奏。
3. **雙詞庫延續**：全關支援「標準英文街機」↔「港式粵拼（附中文意思提示）」即時切換，融入地道港鐵文化（如 `BAADATONG` 八達通、`GWUNTONG` 觀塘、`MONGKOK` 旺角、`MOOKMOON` 幕門）。

---

## 2. 5-Beat 鏡頭軌道流程（5-Beat Camera Rail Flow）

全關沿用 `RailCameraRig`（`Path3D` + `Curve3D`）單一無縫場景（大堂 → 電梯斜坡 → 月台 → 列車車廂透過平滑切鏡／車廂節點動態切換），總軌道長度約 `58m`，全程目標通關時間 **95–120 秒**。

| Beat | 場景段位 | `rail_ratio` / 速度 | HK-AMS 無線電簡報 | 敵人配置（英文 / 港式粵拼） | 核心機關 / QTE |
| :--- | :--- | :--- | :--- | :--- | :--- |
| **BEAT 1/5** | **旺角站大堂・八達通閘機線** | `0.15` / `3.6 m/s` | **陳Sir**：「阿傑，E2 出口落閘頂唔住喇！前面入閘機堆滿屍變乘客，打爆左邊紅色滅火筒開路！」 | 2× 站務員行屍 (`GATE`/`OCTOPUS` ↔ `ZAAPGEI`/`BAADATONG`) + 1× 古惑仔狂屍 (`RUSH` ↔ `CHUNG`) | 紅色滅火筒互動道具：輸入 `FOAM`（粵拼 `PAU`）引爆白霧震退兼秒殺閘口屍群 |
| **BEAT 2/5** | **停電扶手電梯・俯衝紅磚月台** | `0.36` / `3.2 m/s`（鏡頭下俯 `-24°` 沿電梯斜坡推進） | **阿玲**：「條長電梯斷咗電！有血染豬肉佬同狂屍由月台逆行衝上嚟，小心佢哋掟飛刀！」 | 1× 血染豬肉佬 (`ESCALATOR` ↔ `DINTAI`) + 2× 逆行狂屍 (`STEP`, `FALL` ↔ `LOKLAI`, `DIT`) | 陡坡高低差瞄準；豬肉佬喺月台底層蓄力掟旋轉菜刀，測試高張力 mid-word 格擋 |
| **BEAT 3/5** | **觀塘綫紅磚月台・幕門人質危機** | `0.58` / `3.8 m/s` | **阿玲**：「二號月台有人質被卡喺自動幕門後面！得返 10 秒，快啲清晒月台喪屍再打 `OPEN` 救佢！」 | 2× 古惑仔狂屍 (`PLATFORM`, `YELLOW` ↔ `YUETTOI`, `WONGXIN`) + 1× 豬肉佬 (`CLEAVER` ↔ `CHOIDOU`) | **人質＋幕門二段救援**：清場後幕門閃紅燈，10 秒內完成清場回血 `+1 ♥` 兼加 `+500` 分 |
| **BEAT 4/5** | **失控觀塘綫列車突入・跳車 QTE** | `0.76` / `4.6 m/s`（鏡頭急轉面向車頭強光 → 衝刺躍入車門） | **陳Sir**：「係最後一班失控列車！唔停站架！門閂緊喇——快打跳車指令衝入車廂！」 | 列車高速駛入引發**雙段 QTE**：<br>① 門前擋路屍 (`BOARD` ↔ `SOENGCHE`)<br>② 關門「嘟嘟嘟」極限跳入 QTE（3.5 秒內打 `LEAP` / `JUMP` ↔ `TIU` / `CHUNG`） | 成功跳入：獲得「極限登車 +400」兼免費補 `+1` 發 HK-870 散彈；失敗：車門夾傷扣 `1 ♥` 但硬扯入車廂繼續決戰 |
| **BEAT 5/5** | **疾走車廂貫通走廊・暴君車長決戰** | `0.96` / `3.5 m/s`（進入車廂內部主視角，車身持續輕微顛簸搖晃） | **陳Sir**：「車頭失控加速緊！前面係異變咗嘅『暴君車長』！佢識拉緊急掣震散全車，睇準時機打斷佢！」 | 1× 車廂護衛屍 (`TRAIN` ↔ `DEITIT`) + 1× 血染乘客 (`DOOR` ↔ `CHEMOON`) + **Boss：暴君車長（3 階段）** | 車廂高速駛過隧道（UV 捲動頻閃燈帶）＋ 3 階段 Boss 戰（高壓投射物格擋 ＋ 緊急煞車震盪 QTE ＋ 終局散彈轟飛） |

---

## 3. 標誌性香港港鐵視覺與聲畫設計（Signature HK MTR Visuals & Audio）

要令香港玩家第一秒就大嗌「呢個就係旺角站！」，視覺必須抓住以下 5 個辨識度最高嘅元素（全部用低開銷貼圖＋Unshaded Emission 實現）：

### 3.1 旺角站紅磚月台（Mong Kok Signature Red Mosaic）
- **深紅紙皮石馬賽克牆磚**：`512×512` 無縫 Tileable Albedo + Normal + Roughness 貼圖，呈現旺角站招牌酒紅／深紅小方格反光質感，表面加血跡塗鴉與水漬反光。
- **經典港鐵站名書法帶**：橫跨月台牆身嘅黑色橫帶＋白色大型**「旺角 Mong Kok」**字樣，配經典圓柱體紅磚支撐柱。
- **黃色安全線與地面導盲磚**：月台邊緣清晰「請勿超越黃線 / Please stand behind the yellow line」黃黑警告條紋。
- **自動月台幕門（PSD）**：半透明磨砂玻璃門片配上方紅／綠 LED 狀態燈條（失控時瘋狂紅光閃爍），幕門上方懸掛背光燈箱「**觀塘綫 → 往調景嶺 / 往黃埔**」。

### 3.2 失控列車車廂（Runaway Kwun Tong Line Carriage）
- **銀灰不鏽鋼車廂結構**：兩側縱向長椅、紅色貼紙「優先座」、不鏽鋼直立扶手柱、以及會隨車廂加速／急煞擺動嘅**圓形吊環（Hand Straps）**。
- **故障動態路線圖**：車門上方標誌性港鐵「閃燈路線圖」（太子 → **旺角** → 油麻地 → 何文田），全線紅燈失控亂閃。
- **高速隧道疾走感（零幾何開銷）**：車窗外以單一封閉隧道圓筒 Mesh 套用 `ShaderMaterial`，用 `TIME` 捲動暗灰水泥壁＋橙黃色緊急隧道燈帶貼圖，配合間歇性車廂日光燈閃滅，做出時速 80km/h 瘋狂飛馳嘅窒息壓迫感。

### 3.3 港鐵專屬街機音效（AudioManager 新增 SFX）
- `mtr_door_chime.wav`：招牌「嘟嘟嘟嘟嘟」關門提示音（Beat 4 QTE 倒數必備！愈近尾聲 Pitch 愈高！）
- `train_roar_loop.wav`：低頻鐵軌「哐噹—哐噹」高速行駛環境聲（進入 Beat 4–5 取代 `rain_loop.wav`）
- `train_brake_screech.wav`：刺耳金屬急煞尖嘯（暴君車長拉緊急掣前兆提示）
- `electric_arc.wav`：高壓電弧爆裂聲（Boss 投射物拋出與格擋火花）
- `extinguisher_blast.wav`：高壓二氧化碳滅火筒爆裂氣浪聲（Beat 1 `FOAM` 機關）

---

## 4. 新頭目設計：暴君車長（Tyrant Conductor Boss）

### 4.1 視覺與輪廓辨識
- 沿用 `zombie.glb` 骨架（放大至 `height = 2.26m`，寬肩壓迫感壓滿車廂通道），套用專屬 `zombie_skin_conductor.png`（撕裂港鐵深藍制服＋反光黃邊＋金屬胸章＋胸口插住斷裂紅色緊急煞車手柄）與 `zombie_conductor_emission.png`（左眼故障紅燈＋右臂纏繞通電藍色高壓電弧）。
- 右手 `BoneAttachment3D` 掛載**重型帶電訊號鐵杖／斷裂扶手鋼管**，每次蓄力都會發出刺眼藍白電火花。

### 4.2 三階段戰鬥流程與機制（3-Phase Boss Fight）

| 階段 | 英文詞 / 粵拼詞（提示） | 招牌攻擊與機制 | 玩家反制手段 |
| :--- | :--- | :--- | :--- |
| **Phase 1：車廂巡檢** | `CONDUCTOR` / `CHEZOENG`（車長） | 緩步沿車廂中央逼近；每 `4.2s` 蓄力 `0.75s` 擲出**旋轉帶電鋼管**（比普通菜刀快 15%，帶藍電光圈）。 | 隨時 **mid-word panic parry**（打 `ZAP`/`CUT`/`STOP` 或 `DIN`/`ZAM`/`DING`）空中打爆，或撳 HK-870 散彈清場。 |
| **Phase 2：緊急煞車震盪** | `EMERGENCY` / `GANGAP`（緊急） | 破防進 Phase 2 時，暴君咆哮拉扯車頂緊急掣＋**重踏車廂地板（Brake Stomp）**：全車急煞尖嘯、鏡頭劇烈側傾 `±9°`、車廂紅燈閃爆！彈出 `3.2s` 限時防禦 QTE 詞（`BRACE`/`HOLD` 或 `FU`/`DING`）。 | 及時打完防禦 QTE 穩住重心並觸發 Boss 硬直 `1.8s`（絕佳輸出窗口）；失敗則被慣性撞牆扣 `1 ♥` 兼斷 Combo。 |
| **Phase 3：失控超載衝鋒** | `DERAILMENT` / `CHUTGWAI`（出軌） | 隧道窗外光影捲速翻倍、車廂燈泡連續爆閃；暴君移速提升 `1.35×` 進入低頭狂衝，且中途再發動一次帶電飛管＋震盪。 | 快速精準打字觸發 **Combo ×15 子彈時間** 拖慢衝鋒，或留 1 發 **HK-870 散彈** 強行擊退！打完最後一粒字母觸發 `0.30×` 慢動作終結技，暴君被轟穿車尾緊急逃生門跌出黑暗隧道！ |

---

## 5. iPhone Xogot Mobile 60 FPS 效能預算（Performance Budget）

基於 `project.godot` 現有配置（`renderer/rendering_method="mobile"`、`scaling_3d/scale=0.75`、`msaa_3d=0`、`import_etc2_astc=true`），Stage 2 必須嚴格鎖死以下效能紅線，確保 iPhone 13–16 Pro 透過 Xogot 遊玩零掉幀、零發熱降頻：

| 效能項目 | 硬性上限（Budget Cap） | 實作策略與優化技巧 |
| :--- | :--- | :--- |
| **目標幀率** | 穩定 **60 FPS**（Frame Time ≤ `16.0ms`，3D Render ≤ `9.5ms`） | 保持 `TypingHUD` dirty-check 機制，零 per-frame UI 重排；轉場時不即時 `load()` 大資源，啟動時預載 Stage 資源。 |
| **Draw Calls** | 同屏 **≤ 65** | 站台紅磚柱、扶手電梯級、車廂吊環與扶手柱使用共享材質或 `MultiMeshInstance3D`；車廂分為「當前節＋相鄰半節」避免無謂過繪。 |
| **三角形面數（Tris）** | 同屏 **≤ 35,000 tris** | 場景色塊以簡潔 Box/Quad/Cylinder 搭配高質 Normal Map；喪屍重用同一份 `zombie.glb` 實例化，同屏喪屍數控管在 `≤ 4` 隻。 |
| **即時動態光源** | 同屏 **≤ 4 盞**（全部 `shadow_enabled = false`） | 1× 玩家電筒 `SpotLight3D` + 1× 槍口 `OmniLight3D` + 最多 2× 場景氛圍／緊急紅閃燈；所有日光燈管、月台燈箱、閃燈路線圖全用 `Unshaded` + `Emission` 達成零光源開銷發光！ |
| **粒子上限** | 同屏活躍粒子 **≤ 180** | 進入地鐵站後**自動關閉 Stage 1 室外落雨 `CPUParticles3D`**（立慳 110 粒粒子！），將粒子額度轉俾電火花、血花同滅火筒煙霧。 |
| **隧道高速背景** | **1 個 Draw Call** / `0` 動態生成節點 | 車廂外隧道用單一 CylinderMesh + 輕量 `ShaderMaterial`（只做 UV X/Y offset 捲動），嚴禁每幀生成/銷毀 3D 柱體。 |
| **貼圖與 VRAM** | 單關新增貼圖總 VRAM **≤ 48 MB**（ETC2/ASTC 壓縮） | 紅磚牆、地磚、車廂金屬牆統一 `512×512` tileable；路線圖／站名招牌 `1024×512`；Boss 貼圖 `1024×1024`。 |
| **字體與中文字庫** | **0 Missing Glyphs**（防 Xogot 豆腐格 `□`） | 所有 Stage 2 新增廣東話對白、詞庫提示、UI 標題必須重新 subset 寫入 `assets/fonts/hk_arcade_bold.otf`，並通過 `qa/run_godot_qa.sh` 自動檢查。 |

---

## 6. 程式碼架構與擴充建議（不破壞 Stage 1）

為保持專案清爽並支援日後選關／連續街機模式（Stage 1 → Stage 2）：
1. **場景模組化**：新增 `scripts/MtrMongKokStage.gd`（對應 Stage 1 嘅 `MongKokAlley.gd` 介面：`reset_interactive_props()`、`show_hostage()`、`get_hazard_world_position()`、`trigger_hazard_explosion()`），令 `Main.gd` 可用統一 Stage 介面切換。
2. **新投射物外觀**：`Projectile3D.gd` 擴充 `style` 參數（`"cleaver"` 菜刀 / `"electric_pipe"` 暴君帶電鋼管），共用同一套空中攔截與火花粒子邏輯。
3. **暴君 Boss 訊號**：`Zombie3D.gd` 新增 `"conductor"` archetype，沿用現有 `phase_broken` / `threw_cleaver` 並補上 `boss_stomp_triggered(zombie)` 訊號，由 `Main.gd` 觸發車廂鏡頭傾側與防禦 QTE。

---

## 7. 阿 Sam QA 驗收門檻（Sprint B Release Gate）

Sprint B 合併前必須 100% 通過以下自動化＋實機手感測試：
- [ ] **`qa/run_godot_qa.sh` 全綠通過**：擴充 Stage 2 5-Beat Headless Playthrough（覆蓋滅火筒 `FOAM`、扶手電梯下坡瞄準、幕門人質 `OPEN`、失控列車跳車 QTE 成功／失敗兩條分支、暴君車長 3 階段＋緊急煞車 QTE＋Clean Restart）。
- [ ] **0 Engine Warnings / Errors**：無任何 `SCRIPT ERROR`、`Parse Error`、`Target object freed before starting` 或孤兒節點警告。
- [ ] **0 Missing `res://` & 0 Missing Glyphs**：Python 靜態掃描確認所有新貼圖、音效及粵語字元全數齊備。
- [ ] **iPhone Xogot 實機手感驗證**：豎屏虛擬鍵盤輸入零延遲、扶手電梯下俯角度唔會令底層敵人被底部鍵盤遮擋、列車搖晃幅度唔會引致暈 3D，全程穩鎖 60 FPS。
