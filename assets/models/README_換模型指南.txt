# DeadType: Kowloon Reborn — 10 秒替換自訂 3D 模型指南

呢個專案已經內置咗：
- `zombie.glb`（寫實骨架喪屍，帶 `ANIMATION ZOMBIE` 骨架動畫）
- `hk_taxi.glb`（香港紅的士）

## 點樣換入你自己喺 Mixamo / Sketchfab 下載嘅喪屍模型？
1. 將你下載嘅 3D 喪屍 `.glb` 檔案改名為 `zombie.glb`
2. 直接覆蓋呢個資料夾入面嘅 `assets/models/zombie.glb`
3. 唔使改任何 `.tscn` 場景！重新撳 Play：
   - `scripts/Zombie3D.gd` 會**自動計算你新模型嘅身高並縮放去 1.82 米、腳掌自動貼地**
   - 會**自動偵測你 `.glb` 入面嘅動畫名稱**：
     - 包含 `walk` / `run` / `shamble` / `zombie` → 自動做行路動畫
     - 包含 `hit` / `react` / `flinch` → 自動做中槍硬直動畫
     - 包含 `attack` / `bite` / `swipe` → 自動做撲咬動畫
     - 包含 `death` / `die` / `fall` → 自動做倒地動畫（就算只有 1 段行路動畫，程式亦會自動補齊 3D 後仰倒地＋血泊特效！）
4. 如果你換入嘅模型係「背向鏡頭倒後行」，打開 `scripts/Zombie3D.gd`，將第 13 行：
   `@export var model_facing_offset_deg: float = 0.0`
   改成 `180.0` 就即刻轉正面！
