"""Generate an offline proof from the public App Store fields and the 72 PNGs."""
from html import escape
from pathlib import Path
import json

root = Path(__file__).resolve().parents[1]
style = """
* { box-sizing:border-box }
body { margin:auto; max-width:1420px; padding:0 clamp(16px,4vw,72px) 40px; font:16px/1.55 -apple-system,BlinkMacSystemFont,sans-serif; color:#172331; background:#f9fafc }
header { margin:42px 0 20px }
h1,h2,p { margin:0 }
h1 { font-size:clamp(25px,3vw,39px); letter-spacing:-.028em }
h2 { font-size:clamp(20px,2.2vw,30px); letter-spacing:-.02em }
p { color:#536278; margin:4px 0 }
nav { position:sticky; top:0; z-index:1; display:flex; gap:12px 28px; align-items:center; overflow-x:auto; background:#f9fafc; padding:14px 0; border-bottom:1px solid #d2dae4; white-space:nowrap }
a { color:#4033b7; text-decoration-thickness:1px; text-underline-offset:4px }
nav a { font-weight:600; text-decoration:none }
a:hover { color:#006354; text-decoration:underline }
a:focus-visible { outline:3px solid #5141c7; outline-offset:3px }
section { scroll-margin-top:62px; padding:32px 0; border-bottom:1px solid #d2dae4 }
section:target h2 { color:#4033b7 }
.heading { display:flex; flex-wrap:wrap; align-items:baseline; gap:3px 18px }
.heading a { margin-left:auto; font-size:14px }
.photos { display:grid; grid-template-columns:repeat(4,minmax(0,1fr)); gap:clamp(8px,1.5vw,26px); margin-top:18px }
.photos a { display:block }
img { width:100%; height:auto; display:block; outline:1px solid #d5dce5; border-radius:4px }
@media(max-width:850px){.photos{grid-template-columns:repeat(2,minmax(0,1fr))}.heading a{margin-left:0}}
@media print { nav,header {display:none} section {break-inside:avoid;break-after:page} .photos{grid-template-columns:repeat(4,1fr)} }
"""
entries = [
    ('zh-Hans', 'zh-Hans', '简体中文'), ('zh-Hant', 'zh-Hant', '繁體中文'), ('en-US', 'en', 'English'),
    ('ja', 'ja', '日本語'), ('de-DE', 'de', 'Deutsch'), ('es-ES', 'es', 'Español')]
views = [('01-log', '免费记录与历史'), ('02-sample', '免费示例周报'), ('03-pairs', '高级餐前餐后配对'), ('04-pdf', '高级个人报告')]
html = ['''<!doctype html>
<html lang="zh-Hans"><head>
<meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta http-equiv="Content-Security-Policy" content="default-src 'none'; style-src 'unsafe-inline'; img-src 'self' file:">
<title>控糖助手 2.0 · 六语商店预览</title><style>''', style, '''
h3 {margin:20px 0 6px} summary{color:#4033b7;cursor:pointer;font-weight:600} details{margin:18px 0} details p{white-space:pre-wrap;overflow-wrap:anywhere;max-width:84ch;color:#223148;padding:10px 0}
small{color:#536278;font-weight:400} .photos{margin-top:9px} .heading{gap:6px 18px}
</style></head><body><header><h1>控糖助手 2.0 · 六语商店预览</h1>
<p>构建 6 的本地校样。六种语言的 iPhone 中屏与 iPad 主图共 48 张已随 2.0 提交审核。iPhone 大屏另备 24 张，后台沿用中屏四图。点击图片可放大，展开文案可查看商店资料。所有读数均为虚构。</p></header>
<nav aria-label="查看语言">''']
for locale, lang, label in entries:
    html.append(f'<a href="#{lang}" lang="{lang}">{label}</a>')
html.append('</nav><main>')
for locale, lang, label in entries:
    source = f'商店资料/{locale}.json'
    doc = json.loads((root / source).read_text())
    html.append(f'<section id="{lang}"><div class="heading"><h2 lang="{lang}">{escape(doc["name"])}</h2><span>{label} · {locale}</span><a href="{source}">查看原稿</a></div><p lang="{lang}">{escape(doc["subtitle"])}</p>')
    html.append('<details><summary>展开商店文案</summary>')
    for field, title in [('promotionalText', '宣传文本'), ('keywords', '关键词'), ('description', '说明'), ('whatsNew', '此版本的新增内容')]:
        html.append(f'<h3>{title}</h3><p lang="{lang}">{escape(doc[field])}</p>')
    html.append('</details>')
    for device, width, height in [('iPhone-Medium', 1206, 2622), ('iPad', 2064, 2752), ('iPhone', 1320, 2868)]:
        caption = {'iPhone-Medium': 'iPhone 中屏 · 已送审', 'iPad': 'iPad 13 英寸 · 已送审', 'iPhone': 'iPhone 大屏 · 本地备用'}[device]
        html.append(f'<h3>{caption}　<small>{width} × {height} px</small></h3><div class="photos">')
        for name, alt in views:
            path = f'{device}/{lang}/{name}.png'
            if not (root / path).is_file():
                raise FileNotFoundError(path)
            html.append(f'<a href="{path}"><img width="{width}" height="{height}" src="{path}" alt="{label} · {device} · {alt}" loading="lazy"></a>')
        html.append('</div>')
    html.append('</section>')
html.append('</main></body></html>')
(root / '商店预览.html').write_text('\n'.join(html) + '\n')
