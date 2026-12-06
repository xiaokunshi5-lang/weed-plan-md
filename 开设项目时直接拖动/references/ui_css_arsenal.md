# UI 触感 CSS 候选片段与安全挂载参考

> **按需加载**：仅当 `UI审美与开源组件借鉴工作流.md` 生效且需要按钮、开关、加载或校验反馈样式时加载。以下为契约作用域下的可选候选样式，参数与主工作流 `UI-Gate 3` 校准（离散过渡 `100ms–260ms`，显式豁免单次 `600ms` 微光、`650ms` 加载旋转与 `800ms linear` 长按确认）。

## 1. CSS 令牌与 6 类候选触感样式

```css
:root {
  --ui-surface: #18181b;
  --ui-border: rgba(255, 255, 255, 0.14);
  --ui-text: #fafafa;
  --ui-text-muted: #a1a1aa;
  --ui-primary: #3b82f6;
  --ui-primary-glow: rgba(59, 130, 246, 0.4);
  --ui-danger: #ef4444;
  --ui-success: #10b981;
  --ui-radius: 10px;
  --ui-press-duration: 120ms;                         /* 按压反馈时长 */
  --ease-spring: cubic-bezier(0.34, 1.56, 0.64, 1);   /* 弹簧过冲曲线 */
  --ease-out-snappy: cubic-bezier(0.16, 1, 0.3, 1);   /* 离场/出画曲线 */
  --ease-in-out-soft: cubic-bezier(0.4, 0, 0.2, 1);
}

/* 1. 主操作按钮（按压 120ms + scale(0.97)，单次 110deg 微光扫过 600ms） */
.agy-btn {
  position: relative; display: inline-flex; align-items: center; justify-content: center; gap: 8px;
  padding: 10px 18px; min-height: 40px; font-size: 14px; font-weight: 500; cursor: pointer; overflow: hidden;
  color: var(--ui-text); background: var(--ui-surface);
  border: 1px solid var(--ui-border); border-radius: var(--ui-radius);
  transition: transform var(--ui-press-duration) var(--ease-out-snappy),
              opacity var(--ui-press-duration) var(--ease-out-snappy),
              background-color 150ms var(--ease-in-out-soft),
              border-color 150ms var(--ease-in-out-soft);
}
.agy-btn:active:not(:disabled) { transform: scale(0.97); }
.agy-btn:disabled { opacity: 0.5; cursor: not-allowed; }
.agy-btn-primary {
  background: linear-gradient(180deg, #3b82f6 0%, #2563eb 100%);
  border-color: rgba(255, 255, 255, 0.2);
  box-shadow: 0 4px 14px -2px var(--ui-primary-glow);
}
.agy-btn-primary::after {
  content: ""; position: absolute; inset: 0;
  background: linear-gradient(110deg, transparent 25%, rgba(255,255,255,0.28) 50%, transparent 75%);
  transform: translateX(-100%); transition: transform 600ms var(--ease-out-snappy);
}
.agy-btn-primary:hover:not(:disabled)::after { transform: translateX(100%); }

/* 2. 次级描边按钮 */
.agy-btn-secondary { background: transparent; border-color: var(--ui-border); color: var(--ui-text-muted); }
.agy-btn-secondary:hover:not(:disabled) {
  background: rgba(255, 255, 255, 0.06); border-color: rgba(255, 255, 255, 0.28); color: var(--ui-text);
}

/* 3. 破坏性长按确认按钮（800ms linear 进度填充防误触） */
.agy-btn-danger-hold { border-color: rgba(239, 68, 68, 0.4); color: #fca5a5; }
.agy-btn-danger-hold::before {
  content: ""; position: absolute; inset: 0; background: rgba(239, 68, 68, 0.35);
  transform: scaleX(0); transform-origin: left center; transition: transform 150ms var(--ease-out-snappy);
}
.agy-btn-danger-hold.is-holding::before { transform: scaleX(1); transition: transform 800ms linear; }

/* 4. 弹性开关 Toggle（瞬态拉伸 scaleX(1.08)） */
.agy-toggle {
  --thumb-x: 0px; position: relative; width: 44px; height: 24px; padding: 2px;
  background: #27272a; border: 1px solid var(--ui-border); border-radius: 999px; cursor: pointer;
  transition: background-color 180ms var(--ease-in-out-soft);
}
.agy-toggle[aria-checked="true"], .agy-toggle.is-on { --thumb-x: 20px; background: var(--ui-success); }
.agy-toggle-thumb {
  display: block; width: 18px; height: 18px; background: #ffffff; border-radius: 50%;
  transform: translateX(var(--thumb-x)); transition: transform 220ms var(--ease-spring);
}
.agy-toggle:active .agy-toggle-thumb { transform: translateX(var(--thumb-x)) scaleX(1.08); }

/* 5. 加载旋转指示器（650ms）与表单校验错误抖动（±4px） */
.agy-spinner {
  width: 16px; height: 16px; border: 2px solid rgba(255, 255, 255, 0.25);
  border-top-color: currentColor; border-radius: 50%; animation: agy-spin 650ms linear infinite;
}
@keyframes agy-spin { to { transform: rotate(360deg); } }
@keyframes agy-shake-horizontal {
  0%, 100% { transform: translateX(0); }
  20% { transform: translateX(-4px); }
  45% { transform: translateX(4px); }
  70% { transform: translateX(-2px); }
  85% { transform: translateX(2px); }
}
.is-error-shake { animation: agy-shake-horizontal 180ms var(--ease-out-snappy); border-color: var(--ui-danger) !important; }

/* 6. 清晰焦点环与减弱动态效果全局无障碍降级兜底 */
:where(button, a, input, select, textarea, [tabindex]):focus-visible {
  outline: 2px solid var(--ui-primary); outline-offset: 2px;
}
@media (prefers-reduced-motion: reduce) {
  *, *::before, *::after { animation-duration: 0.01ms !important; transition-duration: 0.01ms !important; }
}
```

## 2. `ui_tactile_kit.js`（`v1.1`）默认禁音安全挂载示例

初始化后保持 `'disabled'` 静音；仅在用户主动点击音频开关的手势回调内按需切换为 `'subtle'`，同声传译/语音/媒体应用全程静音（模块路径：`scripts/ui_tactile_kit.js`）。

```html
<button class="agy-btn agy-btn-primary" data-ui-sound="click">保存配置</button>
<button id="sound-toggle" class="agy-btn agy-btn-secondary" type="button" aria-pressed="false">
  开启轻量提示音
</button>
<script type="module">
  import { uiSound, bindDeclarativeUISounds } from './scripts/ui_tactile_kit.js';

  // 初始化后默认保持 'disabled' 静音，严禁自动激活音效
  bindDeclarativeUISounds(document);

  document.getElementById('sound-toggle')?.addEventListener('click', (e) => {
    const enabled = uiSound.mode === 'disabled';
    uiSound.setMode(enabled ? 'subtle' : 'disabled');
    e.currentTarget.setAttribute('aria-pressed', String(enabled));
  });
</script>
```
