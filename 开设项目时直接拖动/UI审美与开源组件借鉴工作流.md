# UI 审美、微交互与开源组件借鉴工作流

> **版本**：`v2.0-Project-Aware`｜**配套文档与脚本**：[核心守则.md](./核心守则.md)、[ui_css_arsenal.md](./references/ui_css_arsenal.md)、[oss_dependency_guard.md](./references/oss_dependency_guard.md)、[ui_tactile_kit.js](./scripts/ui_tactile_kit.js)

> [!IMPORTANT]
> **按需加载门控**：仅在前端/UI 任务，或消费项目 `.agents/PROJECT_CONTRACT.md` 第 7 章声明 `ui_contract_enabled: true` 时加载本文件；非 UI 任务或 `ui_contract_enabled: false` 时严禁加载，常驻上下文开销为 `0`。本文件是**候选 UI 能力库与裁剪规则**，不得凌驾于项目第一要义、质量排序（`P1 > P2 > P3`）及契约第 3 章“必须保持的行为”。

## 1. 风险分级对齐与执行边界

执行任何前端改动前，先配合 [核心守则.md](./核心守则.md) 按 S/M/L 风险分级对齐：

- **先用自己的话复述需求（需求对齐）**：动手改界面前，先用自己的话复述对视觉目标、改动页面/组件范围、保持不变区域与验收效果的理解（S 级微调 `<=3 行` 复述后直行；涉及布局重排或风格调整时先请用户确认理解无误）。
- **用户决策权**：审美风格偏好、布局重构范围、是否启用交互音效必须由用户决定，Agent 严禁擅自拍板或顺手扩大页面改造范围。
- **模糊视觉术语先行辨析**：遇“现代/高级/丝滑/克制”等主观描述，先拆解具体视觉维度（信息层级、留白、边框细腻度、动效幅度）并与用户对齐，再出实现方案。
- **专家做深不做大**：以专家视角主动补全可访问性（语义标签与 `aria-*`）、`@media (prefers-reduced-motion: reduce)` 降级、响应式断点与 `:focus-visible` 焦点环检查，不私自增删业务功能。

## 2. 七条核心准则

1. **契约与主性能优先**：先读 `.agents/PROJECT_CONTRACT.md` 第 1、2、7 章；与项目 P1、性能预算或既有设计系统冲突的规则一律裁剪，未启用项不进入门禁否决。
2. **去 AI 廉价感与克制美学**：拒绝堆砌霓虹渐变、无意义发光与过度模糊；优先沿用项目现有 Design Token，以细腻 1px 微边框、清晰信息层级与呼吸留白提升质感。
3. **物理弹簧曲线与 GPU 合成层**：动效仅操作 `transform` 与 `opacity`，严禁对 `width`/`height`/`top`/`left`/`margin`/`padding` 做高频重排动画；以急速缓出 `cubic-bezier(0.16, 1, 0.3, 1)` 与弹性微过冲 `cubic-bezier(0.34, 1.56, 0.64, 1)` 替代默认 `ease`。
4. **克制微交互与零重型依赖**：坚持“剥壳取核”，优先原生 Web API（`<dialog>`、`@starting-style`、CSS 变量），严禁为简单交互引入重型 JS 动画包。
5. **默认绝对禁音（Opt-In Only）**：交互音效默认保持 `'disabled'`；声学敏感项目永久禁音，未经用户显式授权与用户手势开关严禁发声。
6. **可访问性与降级兜底**：所有可交互控件必须提供语义角色、完整焦点环及 `prefers-reduced-motion` 降级保护，确保低配设备与辅助技术可用。
7. **借鉴必溯源与合规审查**：先复用项目现有设计系统；确需参考外部开源组件或动效时，必须先读 [oss_dependency_guard.md](./references/oss_dependency_guard.md) 逐组件核验许可证、防幻觉包并写入溯源注释，严禁把站点整体误作统一许可。

## 3. 四步执行流与开源借鉴来源

1. **契约与音效门控**：读取 `.agents/PROJECT_CONTRACT.md` 第 1、2、7 章，确认 `ui_contract_enabled`、启用子项与 `audio_sensitive` 状态。
2. **设计系统优先与剥壳取核**：优先复用项目既有组件与样式变量；确需外部借鉴时，只提取轻量 HTML/CSS 片段，不安装黑盒动画巨包。
3. **契约作用域内实现**：仅实装契约启用的控件状态、动效与（经授权的）声画模块，未启用项明确标记 `[不适用]`。
4. **门禁与预览确认**：运行 [watchdog_gate.sh](./scripts/watchdog_gate.sh) 与裁剪后的 `UI-Gate 1–4`，经用户实机预览满意后交付。

确需外部采风时，仅作按需候选来源（严禁当作必装清单，许可均须按 [oss_dependency_guard.md](./references/oss_dependency_guard.md) 逐项核验）：

| 借鉴维度 | 候选开源来源 | 核心参考点 | 许可核验提示 |
| :--- | :--- | :--- | :--- |
| 语义微组件与 Token | `Shadcn/ui`、`21st.dev` | 1px 微边框、HSL 语义灰阶、键盘焦点环 | `Shadcn/ui` 为 MIT；`21st.dev` 须逐组件核验 |
| 轻量视觉与流光 | `Ibelick`、`Magic UI`、`Uiverse.io` | 点阵网格背景、微光按钮、纯 CSS 拟物开关 | `Ibelick`/`Magic UI` 为 MIT；`Uiverse.io` 须逐组件核验 |
| 缓动与交互原语 | `Easings.net`、`animations.dev`、`Motion Primitives` | 黄金缓出/弹簧曲线、状态平滑切换时序 | `Easings` 为 MIT；`Motion Primitives` 区分免费/Pro 授权 |
| 加载器与关键帧 | `CSS-Loaders.com`、`Animista.net` | 单 `<div>` 纯 CSS 加载器、轻量化 `@keyframes` | `CSS-Loaders` 为 MIT；`Animista` 按站点条款复核 |

## 4. 契约作用域下的触感候选标准

> **作用域声明**：以下按钮与控件触感规范统一为**契约作用域下的候选标准（Contract-Scoped）**，仅当 `.agents/PROJECT_CONTRACT.md` 第 7 章启用对应子项且不与 P1、性能预算或既有设计系统冲突时采纳；未启用项不构成缺陷。完整即插即用 CSS/HTML 样板已外链至按需手册 [ui_css_arsenal.md](./references/ui_css_arsenal.md)。

| 候选控件 / 微交互 | 适用场景 | 统一物理参数（与 [ui_css_arsenal.md](./references/ui_css_arsenal.md) 100% 对齐） |
| :--- | :--- | :--- |
| **主行动按钮与按压反馈** | 提交、保存、创建、启动 | 悬浮 `translateY(-1px)` + 单次微光扫过 `110deg`（`600ms`）；按压 `:active` 为 `120ms`、`scale(0.97)`（大卡片 `0.99`，小图标 `0.94`） |
| **次级 / 幽灵按钮** | 取消、筛选、辅助操作 | 按压 `120ms`（`scale(0.98)`），底色与 1px 边框 `150ms` 柔和显影 |
| **异步状态按钮** | 请求、推理、上传、耗时任务 | 点击锁定 `disabled` 与 `min-width` 防宽度抖动；内嵌单 `<div>` 纯 CSS 旋转器（`650ms` 线性旋转） |
| **高危长按确认按钮** | 删除、清空、不可逆重置 | 底部充能条 `scaleX(0 -> 1)` 耗时 `800ms linear`；中途松手 `150ms` 归零防误触 |
| **弹簧拨片开关** | 模式切换、状态开关 | 绑定 `role="switch"` 与 `aria-checked`；滑块 `220ms` 弹性过冲位移，按住瞬态拉伸 `scaleX(1.08)` |
| **错误校验水平抖动** | 表单校验失败、非法拦截 | `180ms` 阻尼水平抖动 `±4px`（`-4px -> +4px -> -2px -> +2px -> 0`），配合危险态边框 |

- **浮层入场规则**：弹窗、下拉菜单与浮层从 `scale(0.95)` 起步（严禁从 `0` 缩放），入场时长 `<= 300ms`。

## 5. 默认禁音铁律与按需声画同步

引用 [ui_tactile_kit.js](./scripts/ui_tactile_kit.js)（`v1.1`）时默认必须保持 `'disabled'`，严禁在未获用户显式授权与用户手势开关前调用 `setMode` 切换至 `'subtle'` 或 `'immersive'` 模式：

1. **声学敏感项目绝对禁音**：契约 `audio_sensitive: true` 或涉及语音识别、同声传译、录音、音视频通话、媒体播放、专注写作的应用，永久锁死 `'disabled'`，不询问、不加载音效脚本。
2. **契约优先，至多一问**：契约已回答音效策略时直接沿用；仅当非敏感且契约未决时，在方案阶段提供一次单选并回写契约第 7 章：
   - **A（默认推荐）`disabled`**：纯 60fps 视觉微交互，完全静音；
   - **B `subtle`**：普通点击静默，仅开关切换、成功、报错时发出极轻提示音；
   - **C `immersive`**：挂载全套微触感合成音，并在界面配备一键静音开关。
3. **用户授权开启后的声画硬约束**：
   - 零外部 `.mp3/.wav/.ogg` 音频文件，统一使用 Web Audio API 实时合成，且必须经用户手势显式开启并提供可见静音开关。
   - **相位与矢量同构**：按压/弹出音效绑定 `pointerdown`（严禁滞后的 `click`）；弹出配频率上滑、按压配频率下潜、报错抖动配双脉冲低频阻尼。
   - **时长与禁区**：音频包络锁死在 `<= 0.35 * 视觉时长`；即便开启沉浸模式，页面滚动、普通打字、鼠标移动与高频轮询严禁发声。

## 6. 看门狗专项门禁（UI-Gate 1–4）与四栏交付

交付前必须先运行 [watchdog_gate.sh](./scripts/watchdog_gate.sh) 完成契约、基线与证据校验，再仅按契约启用范围核查下表（未启用或与 P1 冲突项标记 `[不适用]`，不得否决；净室审查与豁免流程见 [watchdog_and_recovery.md](./references/watchdog_and_recovery.md)）：

| 编号 | 门禁检查项 | 验收标准与显式豁免边界 | 否决级别 |
| :--- | :--- | :--- | :--- |
| **UI-Gate 1** | **交互状态与可访问性** | 启用范围内控件具备 `:hover`、`:active`（按压 `120ms` / `scale(0.97)` 等候选参数）、`:focus-visible`、`:disabled` 与 `aria-*`；具备 `prefers-reduced-motion` 降级；无意外滚动条与文字裁切 | Blocker |
| **UI-Gate 2** | **GPU 合成层与轻量合规** | CSS 动效仅操作 `transform` 与 `opacity`，无重排属性高频动画；未引入重型 JS 动画包；外部借鉴已通过 [oss_dependency_guard.md](./references/oss_dependency_guard.md) 许可与溯源核查 | Major |
| **UI-Gate 3** | **动效时长与显式豁免** | 离散状态过渡控制在 `100ms–260ms`，页面标题/面板入场 `<= 300ms`；**显式豁免**单次微光扫过/加载旋转（`600ms–650ms`）与高危长按确认填充（`800ms linear`）；严禁无豁免的 `500ms+` 拖沓过渡与无限装饰性循环动画 | Major |
| **UI-Gate 4** | **默认禁音与声画合规** | 默认保持 `'disabled'`，`audio_sensitive: true` 项目确认零发声；若用户授权开启，核验零外部音频文件、具备用户手势静音开关、按压音绑 `pointerdown` 且高频动作静音 | Blocker |

**诚实证据与四栏交付**：

- 任何契约启用的检查缺失、跳过或未实测，状态必须记为 `PARTIAL`，严禁宣称 `PASS`。
- 交付固定采用四栏报告：**已实现 / 保持不变 / 尚未验证 / 已拒绝建议及理由**。
- 每次 UI 任务须附最小裁剪记录：`ui_contract_enabled`、`audio_sensitive`、启用与裁剪的 UI-Gate 及契约依据、实测证据、用户实机预览结论。
