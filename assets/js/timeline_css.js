// The looks of the timeline's styles. Their shapes are in layouts.js; the tile itself holds only
// its place, and `.pkt-paper` inside it carries the look, so a change of style can animate one
// without the other. The sheet ships with the hook: the package has no stylesheet of its own,
// and a host's Tailwind cannot see class names that are only ever set from here.

import { adoptStyle } from "./csp.js"

const CSS = `
.pkt-sheet-backdrop{position:fixed;inset:0;z-index:60;background:#0006;opacity:0;transition:opacity .2s}
.pkt-sheet-backdrop.pkt-sheet-open{opacity:1}
.pkt-sheet{position:fixed;left:0;right:0;bottom:0;z-index:61;display:flex;flex-direction:column;max-height:min(78vh,calc(100vh - 3rem));overflow-y:auto;overscroll-behavior:contain;margin:0 auto;width:min(64rem,100%);border-radius:1rem 1rem 0 0;background:var(--color-base-100,#fff);color:var(--color-base-content,#1f2937);box-shadow:0 -10px 40px #0004;transform:translateY(100%);transition:transform .25s cubic-bezier(.2,.8,.2,1)}
.pkt-sheet.pkt-sheet-open{transform:none}
@media (prefers-reduced-motion:reduce){.pkt-sheet,.pkt-sheet-backdrop{transition:none}}
.pkt-sheet-head{position:sticky;top:0;z-index:1;display:flex;align-items:center;gap:.25rem;padding:.75rem .75rem .5rem;background:inherit;border-radius:inherit}
.pkt-sheet-titles{flex:1;min-width:0;text-align:center}
.pkt-sheet-title{margin:0;font-size:1rem;font-weight:600;line-height:1.3;overflow:hidden;text-overflow:ellipsis;white-space:nowrap}
.pkt-sheet-count{margin:0;font-size:.8rem;opacity:.65}
.pkt-sheet-step,.pkt-sheet-close{flex:none;width:2.25rem;height:2.25rem;border:0;border-radius:999px;background:transparent;color:inherit;font-size:1.4rem;line-height:1;cursor:pointer}
.pkt-sheet-close{font-size:1rem}
.pkt-sheet-step:hover:not(:disabled),.pkt-sheet-close:hover{background:color-mix(in oklab,currentColor 10%,transparent)}
.pkt-sheet-step:disabled{opacity:.25;cursor:default}
.pkt-sheet-step:focus-visible,.pkt-sheet-close:focus-visible,.pkt-sheet-tile:focus-visible{outline:2px solid var(--color-primary,#3b82f6);outline-offset:2px}
.pkt-sheet:focus{outline:none}
.pkt-sheet-grid{display:grid;grid-template-columns:repeat(auto-fill,minmax(7.5rem,1fr));flex:none;gap:3px;padding:0 .75rem calc(.75rem + env(safe-area-inset-bottom,0px))}
.pkt-sheet-tile{position:relative;align-self:start;width:100%;height:auto;aspect-ratio:1;padding:0;border:0;border-radius:3px;overflow:hidden;background:var(--color-base-200,#e5e7eb);cursor:pointer}
.pkt-sheet-tile:disabled{cursor:default}
.pkt-sheet-tile img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block}
.pkt-sheet-badge,.pkt-sheet-stack{position:absolute;padding:1px 6px;border-radius:999px;background:#000a;color:#fff;font-size:11px;line-height:16px;font-variant-numeric:tabular-nums;pointer-events:none}
.pkt-sheet-badge{right:5px;bottom:5px}
.pkt-sheet-stack{right:5px;top:5px;font-weight:600}
.pkt-tile{position:absolute;padding:0;margin:0;border:0;background:none;cursor:pointer;pointer-events:auto;color:inherit;-webkit-tap-highlight-color:transparent;contain:layout style;container-type:size}
.pkt-tile:focus-visible{outline:2px solid var(--color-primary,#3b82f6);outline-offset:2px;z-index:4}
.pkt-paper{position:absolute;inset:0;display:block;overflow:hidden;background-color:var(--color-base-200,#e5e7eb);transition:inset .42s cubic-bezier(.2,.8,.2,1),border-radius .42s,box-shadow .42s,transform .42s cubic-bezier(.2,.8,.2,1),background-color .42s,padding .42s}
.pkt-paper img{position:absolute;left:var(--pkt-side,0px);top:var(--pkt-top,0px);width:calc(100% - 2*var(--pkt-side,0px));height:calc(100% - var(--pkt-top,0px) - var(--pkt-foot,0px));object-fit:cover;display:block;transition:left .42s,top .42s,width .42s,height .42s,border-radius .42s}
.pkt-badge{position:absolute;right:6px;bottom:6px;display:none;align-items:center;gap:3px;padding:1px 6px 1px 5px;border-radius:999px;background:#000a;color:#fff;font-size:11px;line-height:16px;font-variant-numeric:tabular-nums;pointer-events:none}
.pkt-tile[data-kind="video"] .pkt-badge{display:inline-flex}
.pkt-badge::before{content:"";border-left:7px solid currentColor;border-top:4px solid transparent;border-bottom:4px solid transparent}
.pkt-meta,.pkt-caption{position:absolute;display:block;opacity:0;pointer-events:none;transition:opacity .3s}
.pkt-stack{position:absolute;right:6px;top:6px;display:none;align-items:center;gap:4px;padding:1px 6px 1px 5px;border-radius:999px;background:#000a;color:#fff;font-size:11px;font-weight:600;line-height:16px;font-variant-numeric:tabular-nums;pointer-events:none}
.pkt-tile[data-stack] .pkt-stack{display:inline-flex}
.pkt-stack::before{content:"";width:8px;height:8px;margin:2px 2px 0 0;border:1.5px solid currentColor;border-radius:2px;box-shadow:2px -2px 0 -0.5px #000a,2px -2px 0 1px currentColor}
.pkt-tile[data-stack] .pkt-paper{box-shadow:3px -3px 0 -1px var(--color-base-100,#fff),3px -3px 0 0 color-mix(in oklab,var(--color-base-content,#000) 28%,transparent)}
.pkt-stack-title{position:absolute;left:6px;bottom:6px;display:none;max-width:calc(100% - 12px);box-sizing:border-box;border:solid transparent;border-width:3px 8px;border-radius:9px;background:#000a;color:#fff;font-size:12px;font-weight:600;line-height:15px;text-align:left;white-space:normal;overflow-wrap:anywhere;overflow:hidden;-webkit-box-orient:vertical;-webkit-line-clamp:3;line-clamp:3;pointer-events:none}
.pkt-tile[data-stack] .pkt-stack-title:not(:empty){display:-webkit-box}
.pkt-tile[data-stack][data-kind="video"] .pkt-stack-title{bottom:28px}
@container (min-height:170px){.pkt-stack-title{-webkit-line-clamp:4;line-clamp:4}}
@container (max-height:109px){.pkt-stack-title{-webkit-line-clamp:2;line-clamp:2}}
@container (max-height:79px){.pkt-stack-title{-webkit-line-clamp:1;line-clamp:1}}
@container (max-width:99px){.pkt-stack-title{left:4px;max-width:calc(100% - 8px);border-width:2px 5px;font-size:11px;line-height:13px}}
@container (max-width:63px) or (max-height:55px){.pkt-tile[data-stack] .pkt-stack-title:not(:empty){display:none}}
[data-active-style="honeycomb"] .pkt-stack-title{left:50%;bottom:10%;max-width:70%;transform:translateX(-50%)}
[data-active-style="honeycomb"] .pkt-tile[data-stack][data-kind="video"] .pkt-stack-title{bottom:22%;max-width:70%}
[data-active-style="prints"] .pkt-stack-title{left:9%;bottom:20%;max-width:82%}
[data-active-style="prints"] .pkt-tile[data-stack][data-kind="video"] .pkt-stack-title{bottom:calc(20% + 22px)}
[data-active-style="film"] .pkt-stack-title,[data-active-style="film"] .pkt-tile[data-stack][data-kind="video"] .pkt-stack-title{left:6%;top:calc(15% + 22px);bottom:auto;max-width:88%}
[data-active-style="details"] .pkt-tile[data-stack] .pkt-stack-title,[data-active-style="calendar"] .pkt-tile[data-stack] .pkt-stack-title{display:none}
.pkt-peek{position:fixed;z-index:70;width:288px;max-width:calc(100vw - 20px);box-sizing:border-box;padding:12px;border-radius:12px;background:var(--color-base-100,#fff);color:var(--color-base-content,#1f2937);box-shadow:0 10px 30px #0005,0 0 0 1px color-mix(in oklab,currentColor 12%,transparent);pointer-events:none;animation:pkt-peek-in .12s ease-out}
@keyframes pkt-peek-in{from{opacity:0;transform:translateY(4px)}}
@media (prefers-reduced-motion:reduce){.pkt-peek{animation:none}}
.pkt-peek-title{margin:0;font-size:15px;font-weight:600;line-height:1.3;overflow-wrap:break-word}
.pkt-peek-facts{margin:4px 0 0;font-size:12px;line-height:1.35;opacity:.7}
.pkt-peek-text{margin:8px 0 0;font-size:13px;line-height:1.4;overflow:hidden;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:4;line-clamp:4;white-space:pre-line;overflow-wrap:break-word}
.pkt-peek-pages{display:grid;grid-template-columns:repeat(4,1fr);gap:4px;margin-top:10px}
.pkt-peek-page{position:relative;display:block;aspect-ratio:1;overflow:hidden;border-radius:6px;background:var(--color-base-200,#e5e7eb)}
.pkt-peek-page img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover;display:block}
.pkt-peek-play{position:absolute;right:3px;bottom:3px;padding:0 4px;border-radius:999px;background:#000a;color:#fff;font-size:10px;line-height:14px}
.pkt-peek-more{position:absolute;inset:0;display:flex;align-items:center;justify-content:center;background:#0009;color:#fff;font-size:15px;font-weight:600}

[data-active-style="rows"] .pkt-paper{border-radius:3px}
[data-active-style="columns"] .pkt-paper{border-radius:10px}
[data-active-style="mosaic"] .pkt-paper{border-radius:12px}
[data-active-style="whole"] .pkt-paper{border-radius:2px;box-shadow:0 1px 3px #0003}
[data-active-style="feed"] .pkt-paper{border-radius:16px;box-shadow:0 10px 30px -14px #0007}
[data-active-style="honeycomb"] .pkt-paper{border-radius:50%}
[data-active-style="honeycomb"] .pkt-badge{right:50%;transform:translateX(50%)}
[data-active-style="honeycomb"] .pkt-stack{right:50%;top:8%;transform:translateX(50%)}
[data-active-style="honeycomb"] .pkt-tile[data-stack] .pkt-paper,[data-active-style="details"] .pkt-tile[data-stack] .pkt-paper,[data-active-style="calendar"] .pkt-tile[data-stack] .pkt-paper{box-shadow:none}
[data-active-style="prints"] .pkt-stack{top:7%;right:9%}
[data-active-style="film"] .pkt-stack{top:15%;right:6%}
[data-active-style="details"] .pkt-stack{left:9px;right:auto;top:9px;padding:0 4px;font-size:9px}
[data-active-style="details"] .pkt-stack::before{display:none}
[data-active-style="calendar"] .pkt-stack{right:3px;top:3px;padding:0 4px;font-size:9px;line-height:13px}
[data-active-style="calendar"] .pkt-stack::before{display:none}

[data-active-style="prints"] .pkt-paper{--pkt-side:6%;--pkt-top:5%;--pkt-foot:17%;background-color:#fbfaf5;border-radius:2px;box-shadow:0 1px 2px #0003,0 8px 18px -8px #0006;transform:rotate(var(--pkt-tilt,0deg))}
[data-active-style="prints"] .pkt-caption{opacity:1;left:6%;right:6%;bottom:0;height:17%;display:flex;align-items:center;justify-content:center;color:#57534e;font:italic 500 clamp(9px,1.2vw,13px)/1 ui-serif,Georgia,serif;white-space:nowrap;overflow:hidden}
[data-active-style="prints"] .pkt-badge{bottom:20%;right:9%}
[data-active-style="prints"] .pkt-paper,[data-active-style="prints"] .pkt-paper img{outline:1px solid transparent;will-change:transform}
@media (hover:hover){[data-active-style="prints"] .pkt-tile:hover{z-index:3}[data-active-style="prints"] .pkt-tile:hover .pkt-paper{transform:rotate(0deg) scale(1.05);box-shadow:0 2px 4px #0003,0 16px 28px -10px #0007}}

[data-active-style="film"] .pkt-paper{--pkt-side:3%;--pkt-top:13%;--pkt-foot:13%;background-color:#111113;border-radius:0}
[data-active-style="film"] .pkt-paper::before,[data-active-style="film"] .pkt-paper::after{content:"";position:absolute;left:0;right:0;height:6%;background:repeating-linear-gradient(90deg,transparent 0 6px,#e7e5e4d9 6px 13px,transparent 13px 19px);border-radius:1px}
[data-active-style="film"] .pkt-paper::before{top:3.5%}
[data-active-style="film"] .pkt-paper::after{bottom:3.5%}
[data-active-style="film"] .pkt-paper img{border-radius:3px}
[data-active-style="film"] .pkt-caption{opacity:1;right:6%;bottom:13.5%;color:#fbbf24;font:600 10px/1.2 ui-monospace,Menlo,monospace;text-shadow:0 0 3px #000}
[data-active-style="film"] .pkt-badge{left:6%;right:auto;bottom:15%}

[data-active-style="details"] .pkt-tile{border-radius:12px}
@media (hover:hover){[data-active-style="details"] .pkt-tile:hover{background:color-mix(in oklab,var(--color-base-content,#000) 6%,transparent)}}
[data-active-style="details"] .pkt-paper{inset:6px auto 6px 6px;width:60px;border-radius:9px}
[data-active-style="details"] .pkt-badge{left:9px;right:auto;bottom:9px;padding:0 4px;font-size:9px}
[data-active-style="details"] .pkt-meta{opacity:1;left:78px;right:10px;top:50%;transform:translateY(-50%);text-align:left;line-height:1.3;overflow:hidden;white-space:nowrap}
.pkt-name{display:block;overflow:hidden;text-overflow:ellipsis;font-size:14px;font-weight:600}
.pkt-sub{display:block;overflow:hidden;text-overflow:ellipsis;font-size:12px;opacity:.62;font-variant-numeric:tabular-nums}

.pkt-check{position:absolute;left:6px;top:6px;width:22px;height:22px;border-radius:50%;border:2px solid #fffd;background:#0003;box-shadow:0 0 0 1px #0002;opacity:0;transform:scale(.8);transition:opacity .14s,transform .14s,background-color .14s;display:none}
[data-selectable="true"] .pkt-check{display:block}
.pkt-check::after{content:"";position:absolute;left:5.5px;top:2px;width:6px;height:10px;border:solid #fff;border-width:0 2px 2px 0;transform:rotate(42deg);opacity:0}
@media (hover:hover){.pkt-tile:hover .pkt-check{opacity:1;transform:scale(1)}}
[data-selecting="true"] .pkt-check{opacity:1;transform:scale(1)}
.pkt-tile[data-selected] .pkt-check{background:var(--color-primary,#2563eb);border-color:var(--color-primary,#2563eb);opacity:1;transform:scale(1)}
.pkt-tile[data-selected] .pkt-check::after{opacity:1}
.pkt-tile[data-selected] .pkt-paper{transform:scale(.9);border-radius:10px;box-shadow:0 0 0 2px var(--color-primary,#2563eb)}
[data-active-style="prints"] .pkt-tile[data-selected] .pkt-paper{transform:rotate(var(--pkt-tilt,0deg)) scale(.93)}
[data-active-style="honeycomb"] .pkt-tile[data-selected] .pkt-paper{border-radius:50%}
[data-active-style="details"] .pkt-tile[data-selected]{background:color-mix(in oklab,var(--color-primary,#2563eb) 12%,transparent)}
[data-active-style="details"] .pkt-tile[data-selected] .pkt-paper{transform:none;box-shadow:none;border-radius:9px}
[data-active-style="details"] .pkt-check{left:auto;right:12px;top:50%;margin-top:-11px;border-color:color-mix(in oklab,var(--color-base-content,#000) 45%,transparent);background:transparent}
[data-active-style="honeycomb"] .pkt-check{left:14%;top:14%}
[data-dragging="true"]{user-select:none;-webkit-user-select:none;cursor:crosshair}
[data-selectable="true"] .pkt-tile{-webkit-touch-callout:none;-webkit-user-select:none;user-select:none}
.pkt-marquee{position:absolute;z-index:6;border:1px solid var(--color-primary,#2563eb);background:color-mix(in oklab,var(--color-primary,#2563eb) 16%,transparent);border-radius:3px;pointer-events:none}

[data-active-style="calendar"] .pkt-paper{border-radius:4px}
[data-active-style="calendar"] .pkt-badge{right:3px;bottom:3px;padding:3px 3px 3px 4px;gap:0;font-size:0;line-height:0}
[data-active-style="calendar"] .pkt-check{width:18px;height:18px;left:4px;top:4px}
[data-active-style="calendar"] .pkt-check::after{left:4px;top:1px;width:5px;height:9px}
.pkt-cal{position:absolute;left:0;right:0;pointer-events:none;animation:pkt-cal-in .3s ease-out}
.pkt-cal-back{z-index:-1}
.pkt-cal-front{z-index:2}
.pkt-cal>div{position:absolute}
.pkt-cal-wd{display:flex;align-items:center;justify-content:center;font-size:11px;font-weight:600;letter-spacing:.04em;text-transform:uppercase;opacity:.55}
.pkt-cal-day{border-radius:6px;background:color-mix(in oklab,var(--color-base-content,#000) 4%,transparent)}
.pkt-cal-front .pkt-cal-day{background:none}
.pkt-cal-num{position:absolute;top:3px;right:5px;min-width:18px;padding:0 4px;border-radius:999px;text-align:center;font-size:12px;font-weight:600;line-height:18px;font-variant-numeric:tabular-nums;opacity:.5}
.pkt-cal-future{opacity:.45}
.pkt-cal-weekend .pkt-cal-num,.pkt-cal-wd.pkt-cal-weekend{opacity:.38}
.pkt-cal-full .pkt-cal-num{opacity:1;color:#fff;text-shadow:0 1px 3px #000b,0 0 1px #000a}
.pkt-cal-today .pkt-cal-num{opacity:1;color:var(--color-primary-content,#fff);background:var(--color-primary,#2563eb);text-shadow:none}
.pkt-cal-more{display:flex;align-items:center;justify-content:center;border-radius:4px;background:#0009;color:#fff;font-weight:600;font-variant-numeric:tabular-nums}
.pkt-cal-count{position:absolute;left:3px;bottom:3px;padding:0 5px;border-radius:999px;background:#000a;color:#fff;font-size:10px;font-weight:600;line-height:15px;font-variant-numeric:tabular-nums}
@keyframes pkt-cal-in{from{opacity:0}}

.pkt-header{display:flex;align-items:center;gap:8px}
.pkt-section-check{pointer-events:auto;position:relative;width:20px;height:20px;padding:0;border-radius:50%;border:2px solid color-mix(in oklab,var(--color-base-content,#000) 40%,transparent);background:none;cursor:pointer;opacity:0;transition:opacity .14s}
.pkt-section-check::after{content:"";position:absolute;left:4.5px;top:1.5px;width:6px;height:10px;border:solid color-mix(in oklab,var(--color-base-content,#000) 55%,transparent);border-width:0 2px 2px 0;transform:rotate(42deg)}
@media (hover:hover){.pkt-header:hover .pkt-section-check,.pkt-section-check:focus-visible{opacity:1}}
[data-selecting="true"] .pkt-section-check{opacity:1}
.pkt-month-more{pointer-events:auto;display:inline-flex;align-items:center;justify-content:center;min-width:28px;height:24px;margin-left:-4px;padding:0 6px;border:0;border-radius:999px;background:none;color:inherit;font:inherit;font-weight:700;letter-spacing:1px;line-height:1;cursor:pointer;opacity:.45;transition:opacity .14s,background-color .14s}
.pkt-month-more:hover,.pkt-month-more:focus-visible,.pkt-month-more[aria-expanded="true"]{opacity:1;background:color-mix(in oklab,var(--color-base-content,#000) 10%,transparent)}
.pkt-month-menu{position:fixed;z-index:60;min-width:12rem;padding:4px;border-radius:12px;border:1px solid color-mix(in oklab,var(--color-base-content,#000) 12%,transparent);background:var(--color-base-100,#fff);color:var(--color-base-content,#111);box-shadow:0 10px 30px #0003;font-size:.875rem}
.pkt-month-menu-item{display:flex;width:100%;align-items:center;gap:8px;padding:8px 10px;border:0;border-radius:8px;background:none;color:inherit;font:inherit;text-align:left;cursor:pointer;white-space:nowrap}
.pkt-month-menu-item:hover,.pkt-month-menu-item:focus-visible{outline:none;background:color-mix(in oklab,var(--color-base-content,#000) 8%,transparent)}
.pkt-month-menu-icon{width:16px;height:16px;opacity:.7}
.pkt-chapter--sky{--pkt-ch:#0ea5e9}
.pkt-chapter--rose{--pkt-ch:#f43f5e}
.pkt-chapter--amber{--pkt-ch:#f59e0b}
.pkt-chapter--emerald{--pkt-ch:#10b981}
.pkt-chapter--violet{--pkt-ch:#8b5cf6}
.pkt-chapter--slate{--pkt-ch:#64748b}
.pkt-banner-host{display:block;pointer-events:none}
.pkt-banner{position:relative;overflow:hidden;pointer-events:auto}
.pkt-banner[data-chapter-edit]{cursor:pointer}
.pkt-banner-edit{position:absolute;z-index:3;display:grid;place-items:center;border-radius:999px;transition:opacity .14s}
.pkt-banner-cover img{position:absolute;inset:0;width:100%;height:100%;object-fit:cover}
.pkt-banner-emoji{line-height:1}
.pkt-banner-badge{display:none}
.pkt-banner--tile{container-type:size}
.pkt-banner--tile .pkt-banner{position:absolute;inset:0;display:block;border-radius:6px;background:color-mix(in oklab,var(--pkt-ch) 32%,var(--color-base-200,#e5e7eb));box-shadow:inset 0 0 0 1px color-mix(in oklab,var(--pkt-ch) 40%,transparent)}
.pkt-banner--tile .pkt-banner::before{content:"";position:absolute;z-index:2;left:10px;top:0;width:14px;height:20px;background:var(--pkt-ch);clip-path:polygon(0 0,100% 0,100% 100%,50% 72%,0 100%);filter:drop-shadow(0 1px 1px #0006)}
.pkt-banner--tile .pkt-banner-cover{position:absolute;inset:0;display:grid;place-items:center}
.pkt-banner--tile .pkt-banner-emoji{font-size:clamp(22px,28cqmin,56px);transform:translateY(-22%)}
.pkt-banner--tile .pkt-banner-cover:has(img) .pkt-banner-emoji{display:none}
.pkt-banner--tile .pkt-banner-text{position:absolute;left:0;right:0;bottom:0;display:flex;flex-direction:column;gap:1px;padding:28px 9px 8px 10px;color:#fff;background:linear-gradient(to top,#000d 0%,#0009 55%,transparent);text-shadow:0 1px 2px #0008}
.pkt-banner--tile .pkt-banner-kicker{font-size:10px;font-weight:700;letter-spacing:.08em;line-height:1.3;text-transform:uppercase;color:color-mix(in oklab,var(--pkt-ch) 50%,#fff);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pkt-banner--tile .pkt-banner-title{font-size:14px;font-weight:700;line-height:1.2;overflow:hidden;overflow-wrap:break-word;display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:3;line-clamp:3}
.pkt-banner--tile .pkt-banner-meta{font-size:11px;line-height:1.3;opacity:.85;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;font-variant-numeric:tabular-nums}
.pkt-banner--tile .pkt-banner-desc{display:none}
.pkt-banner--tile .pkt-banner-edit{right:6px;top:6px;width:28px;height:28px;color:#fff;background:#000a;opacity:0}
.pkt-banner--tile .pkt-section-check{position:absolute;z-index:3;right:40px;top:10px}
@media (hover:hover){.pkt-banner[data-chapter-edit]:hover .pkt-banner-edit,.pkt-banner-edit:focus-visible{opacity:1}}
@media (hover:none){.pkt-banner--tile .pkt-banner-edit{opacity:.8}}
.pkt-banner--sub.pkt-banner--tile .pkt-banner{box-shadow:inset 0 0 0 2px color-mix(in oklab,var(--pkt-ch) 55%,transparent)}
.pkt-banner--sub.pkt-banner--tile .pkt-banner::before{width:10px;height:14px;left:8px}
.pkt-banner--sub .pkt-banner-kicker{text-transform:none;letter-spacing:0;font-weight:600}
@container (max-width:120px){.pkt-banner--tile .pkt-banner-kicker{display:none}.pkt-banner--tile .pkt-banner-text{padding:20px 6px 6px 7px}.pkt-banner--tile .pkt-banner-title{font-size:12px;-webkit-line-clamp:2;line-clamp:2}.pkt-banner--tile .pkt-banner-meta{font-size:10px}}
@container (max-width:79px) or (max-height:59px){.pkt-banner--tile .pkt-banner-text{display:none}.pkt-banner--tile .pkt-banner-cover:has(img) .pkt-banner-emoji{display:block;position:relative;z-index:1;font-size:22px;transform:none;filter:drop-shadow(0 1px 2px #000a)}}
@container (min-height:60px) and (max-height:96px) and (min-width:200px){.pkt-banner--tile .pkt-banner-cover{right:auto;width:100cqh}.pkt-banner--tile .pkt-banner-emoji{transform:none;font-size:32px}.pkt-banner--tile .pkt-banner-text{left:calc(100cqh + 4px);top:0;right:70px;justify-content:center;padding:4px 10px;color:var(--color-base-content,#111);background:none;text-shadow:none}.pkt-banner--tile .pkt-banner-kicker{color:color-mix(in oklab,var(--pkt-ch) 75%,var(--color-base-content,#000))}.pkt-banner--tile .pkt-banner-title{-webkit-line-clamp:1;line-clamp:1}.pkt-banner--tile .pkt-banner{background:color-mix(in oklab,var(--pkt-ch) 12%,var(--color-base-100,#fff))}.pkt-banner--tile .pkt-banner-edit{top:50%;margin-top:-14px;color:var(--color-base-content,#111);background:none}.pkt-banner--tile .pkt-section-check{top:50%;margin-top:-10px}}
.pkt-banner--line{padding:6px 0}
.pkt-banner-host.pkt-banner-fill{padding-left:8px;padding-right:8px}
.pkt-banner--sub.pkt-banner--line{padding-left:18px}
.pkt-banner-fill.pkt-banner--sub.pkt-banner--line{padding-left:26px}
.pkt-banner--line .pkt-banner{display:flex;align-items:center;height:100%;padding:0 40px 0 12px;border-radius:999px;background:color-mix(in oklab,var(--pkt-ch) 14%,var(--color-base-100,#fff));box-shadow:inset 0 0 0 1px color-mix(in oklab,var(--pkt-ch) 30%,transparent)}
.pkt-banner--line .pkt-banner::before{content:"";flex:none;width:8px;height:8px;margin-right:8px;border-radius:999px;background:var(--pkt-ch)}
.pkt-banner--line .pkt-banner-cover,.pkt-banner--line .pkt-banner-kicker,.pkt-banner--line .pkt-banner-desc{display:none}
.pkt-banner--line .pkt-banner-text{display:flex;align-items:baseline;gap:8px;min-width:0;flex:1}
.pkt-banner--line .pkt-banner-title{min-width:0;font-size:14px;font-weight:650;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.pkt-banner--line .pkt-banner-meta{flex:none;font-size:12px;opacity:.7;white-space:nowrap;font-variant-numeric:tabular-nums}
.pkt-banner--line .pkt-banner-edit{right:6px;top:50%;margin-top:-12px;width:24px;height:24px;color:var(--color-base-content,#000);opacity:.55}
.pkt-banner--line .pkt-section-check{position:absolute;right:36px;top:50%;margin-top:-10px}
.pkt-chip{pointer-events:auto;display:inline-flex;align-items:center;max-width:14rem;padding:1px 9px;border-radius:999px;border:0;cursor:pointer;font-size:12px;font-weight:600;line-height:20px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis;color:color-mix(in oklab,var(--pkt-ch) 70%,var(--color-base-content,#000));background:color-mix(in oklab,var(--pkt-ch) 16%,transparent)}
.pkt-chip--after{font-weight:500;background:none;box-shadow:inset 0 0 0 1px color-mix(in oklab,var(--pkt-ch) 35%,transparent)}
.pkt-chapter-swatch{position:relative;display:block;width:30px;height:30px;border-radius:999px;cursor:pointer;background:var(--pkt-ch);box-shadow:0 0 0 2px var(--color-base-100,#fff),0 0 0 3px color-mix(in oklab,var(--pkt-ch) 40%,transparent)}
.pkt-chapter-swatch:has(input:checked){box-shadow:0 0 0 2px var(--color-base-100,#fff),0 0 0 4px var(--pkt-ch)}
.pkt-chapter-swatch:has(input:focus-visible){outline:2px solid var(--color-base-content,#000);outline-offset:4px}
.pkt-pending{display:none}
.pkt-tile[data-pending]{cursor:progress}
.pkt-tile[data-pending] .pkt-paper{background-image:linear-gradient(100deg,transparent 30%,color-mix(in oklab,var(--color-base-100,#fff) 70%,transparent) 50%,transparent 70%);background-size:200% 100%;animation:pkt-shimmer 1.6s linear infinite}
.pkt-tile[data-pending] .pkt-paper img:not([src]){display:none}
.pkt-tile[data-pending] .pkt-paper img{filter:blur(1.5px) saturate(.85);opacity:.8}
.pkt-tile[data-pending] .pkt-pending{display:block;position:absolute;left:50%;top:50%;width:24px;height:24px;margin:-12px 0 0 -12px;border-radius:50%;border:3px solid #fff;border-top-color:transparent;filter:drop-shadow(0 0 2px #0009);animation:pkt-spin .8s linear infinite;z-index:1}
.pkt-tile[data-pending] .pkt-check{display:none}
@keyframes pkt-shimmer{from{background-position:200% 0}to{background-position:-200% 0}}
@keyframes pkt-spin{to{transform:rotate(360deg)}}
@media (prefers-reduced-motion:reduce){.pkt-paper,.pkt-paper img,.pkt-meta,.pkt-caption,.pkt-check{transition:none}.pkt-cal{animation:none}.pkt-tile[data-pending] .pkt-paper{animation:none}.pkt-tile[data-pending] .pkt-pending{animation-duration:2.4s}}
`

let installed = false

/** Put the sheet on the page, once. A constructed sheet needs no inline `<style>` for a strict CSP. */
export function installTimelineCss() {
  if (installed || typeof document === "undefined") return
  installed = true
  try {
    const sheet = new CSSStyleSheet()
    sheet.replaceSync(CSS)
    document.adoptedStyleSheets = [...document.adoptedStyleSheets, sheet]
  } catch (_error) {
    const style = adoptStyle(document.createElement("style"))
    style.textContent = CSS
    document.head.appendChild(style)
  }
}
