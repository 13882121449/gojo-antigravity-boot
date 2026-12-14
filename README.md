# Antigravity × 五条悟 开机动画（Gojo Boot Animation）

为 Windows 端 **Antigravity** 打造的五条悟 GPU WebGL 影院级开机动画与无边框全屏启动器。

## 效果亮点
- **Act I · 六眼觉醒**：曲线黑丝眼罩上掀 → 五条悟「六眼」双瞳苍蓝折射扫光 → 8 采样径向动态模糊潜入 + 水墨闪切
- **Act II · 0.2s 领域结印**：交叠指尖明暗浮现 + GLSL 实时白蓝轮廓电光 + `領域展開 / 無量空処` 竖排字幕 + `0.2s` 信息过载强闪
- **Act III · 无量空处 × ANTIGRAVITY**：纯黑日蚀球 + 羽毛状白蓝日冕 + 三层弯曲星流 + 4,800 颗 3D GPU 粒子 + 自绘 `∞` 与 `ANTIGRAVITY`

## 文件说明
- `gojo-boot-animation.html`：单文件独立预览版（内置全部原画、GLSL 着色器与 Web Audio 混响音效，双击即可观看，支持 `F` 全屏、`R` 带音效重播、进度条拖动）
- `gojo-splash-screen.html`：无界面全屏开机闪屏版（自动播完 5.8 秒后淡出关闭，按 `Esc` 可跳过）
- `launch-antigravity-gojo.ps1` / `launch-antigravity-gojo.vbs`：静默 Windows 启动器（无黑框弹窗，先全屏播开机动画再自动拉起 Antigravity，不修改软件本体）
