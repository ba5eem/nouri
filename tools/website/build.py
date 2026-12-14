"""Builds website/ from the sources in this folder. Run: python3 tools/website/build.py"""
import os, re, json, html, glob
D = os.path.dirname(os.path.abspath(__file__)) + '/'
ROOT = os.path.normpath(D + '../..') + '/'
OUT = ROOT + 'website/'
SITE = 'https://nouri.cyclebyte.dev'
GH = 'https://github.com/ba5eem/nouri'

symbols = open(D + 'symbols.svg').read()
icons = open(D + 'icons.svg').read().strip()
SPRITE = '<svg width="0" height="0" style="position:absolute" aria-hidden="true"><defs>\n' + symbols + '\n' + icons + '\n</defs></svg>'

NAV = [('About', '/about/'), ('How it’s built', '/how-it-was-built/'), ('Support', '/support/'), ('Privacy', '/privacy/'), ('GitHub', GH)]

def head(title, desc, path, extra=''):
    url = SITE + path
    return f'''<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<title>{title}</title>
<meta name="description" content="{desc}">
<link rel="canonical" href="{url}">
<meta name="theme-color" content="#F7F2E6">
<meta name="apple-itunes-app" content="app-id=6846930363">
<meta name="color-scheme" content="light">
<link rel="icon" href="/favicon.svg" type="image/svg+xml">
<link rel="icon" href="/favicon.png" type="image/png" sizes="64x64">
<link rel="apple-touch-icon" href="/apple-touch-icon.png">
<link rel="preload" href="/assets/bricolage.woff2" as="font" type="font/woff2" crossorigin>
<link rel="stylesheet" href="/assets/site.css">
<meta property="og:type" content="website">
<meta property="og:site_name" content="Nouri">
<meta property="og:title" content="{title}">
<meta property="og:description" content="{desc}">
<meta property="og:url" content="{url}">
<meta property="og:image" content="{SITE}/assets/og.png">
<meta property="og:image:width" content="1200">
<meta property="og:image:height" content="630">
<meta property="og:image:alt" content="Nouri: For the love of food. A plate of soft, colorful food shapes.">
<meta name="twitter:card" content="summary_large_image">
{extra}</head>
<body>
{SPRITE}
<a class="skip" href="#main">Skip to content</a>
'''

def nav(path):
    items = ''.join(
        f'<li><a href="{h}"{" aria-current=\"page\"" if h == path else ""}>{n}</a></li>' for n, h in NAV)
    return f'''<nav aria-label="Main">
  <div class="wrap">
    <a class="brand" href="/" aria-label="Nouri home"><svg class="s" aria-hidden="true"><use href="#pip"/></svg>Nouri</a>
    <ul class="links">{items}</ul>
    <details class="menu"><summary>Menu</summary><ul>{items}<li><a href="/terms/">Terms</a></li><li><a href="/accessibility/">Accessibility</a></li></ul></details>
    <a class="btn dark" href="https://apps.apple.com/us/app/nouri-by-cyclebyte/id6846930363">Get Nouri</a>
  </div>
</nav>
'''

FOOT = f'''<footer>
  <div class="wrap">
    <div>
      <a class="brand" href="/" style="margin-bottom:14px"><svg class="s" aria-hidden="true"><use href="#pip"/></svg>Nouri</a>
      <p>© 2026 Cyclebyte LLC. Nouri is free, open source software under the MIT license. For general information only, not medical advice. For adults 18 and older.</p>
    </div>
    <ul aria-label="Footer">
      <li><a href="/about/">About</a></li>
      <li><a href="/how-it-was-built/">How it’s built</a></li>
      <li><a href="/privacy/">Privacy</a></li>
      <li><a href="/terms/">Terms</a></li>
      <li><a href="/support/">Support</a></li>
      <li><a href="/accessibility/">Accessibility</a></li>
      <li><a href="{GH}">GitHub</a></li>
    </ul>
  </div>
</footer>
</body>
</html>
'''

def page_head(h1, lede, shape, fill, tint, meta=''):
    m = f'<p class="meta">{meta}</p>' if meta else ''
    return f'''<header class="page-head" style="--tint:{tint}">
  <div class="wrap">
    <div><h1>{h1}</h1><p class="lede">{lede}</p>{m}</div>
    <svg class="big breathe" viewBox="0 0 100 100" aria-hidden="true" fill="{fill}"><use href="#{shape}"/></svg>
  </div>
</header>
'''

def doc(sections, toc=True, cls='prose'):
    """sections: list of (id, title, html)"""
    t = ''
    if toc:
        t = '<aside class="toc" aria-label="On this page"><b>On this page</b><ol>' + ''.join(
            f'<li><a href="#{i}">{html.escape(n)}</a></li>' for i, n, _ in sections) + '</ol></aside>'
    body = ''.join(f'<h2 id="{i}">{html.escape(n)}</h2>\n{c}\n' for i, n, c in sections)
    return f'<div class="doc"><div class="wrap">{t}<div class="{cls}">{body}</div></div></div>\n'

def write(rel, s):
    p = OUT + rel
    os.makedirs(os.path.dirname(p), exist_ok=True)
    open(p, 'w').write(s)

# ---------- Home ----------
ld = {
    "@context": "https://schema.org", "@type": "MobileApplication", "name": "Nouri",
    "description": "A free food journal for iPhone that celebrates what you eat. Every meal becomes a shape, every day a still life.",
    "operatingSystem": "iOS 17 or later", "applicationCategory": "HealthApplication",
    "offers": {"@type": "Offer", "price": "0", "priceCurrency": "USD"},
    "url": SITE + "/", "image": SITE + "/assets/og.png",
    "author": {"@type": "Organization", "name": "Cyclebyte LLC"},
    "license": "https://opensource.org/licenses/MIT", "codeRepository": GH,
}
home_main = open(D + 'home-main.html').read()
write('index.html',
      head('Nouri: For the love of food',
           'Nouri is a free food journal for iPhone that celebrates what you eat. Every meal becomes a shape, every day a still life. No ads, no tracking, no subscriptions. Open source.',
           '/', f'<script type="application/ld+json">{json.dumps(ld)}</script>\n')
      + nav('/') + home_main + '\n' + FOOT)

# ---------- About ----------
about = [
 ('why', 'Why Nouri exists', '''<p>Most food apps are built around a number. You open them, you’re told how far over or under you are, and the meal you enjoyed becomes a small test you passed or failed.</p>
<p>Nouri starts somewhere else. Food is one of the best parts of a day: the people you share it with, the colors on the plate, the small rituals of breakfast and the long ones of dinner. Nouri helps you notice what you eat and enjoy it, and keeps the science close by for when you’re curious.</p>
<div class="cards">
<div class="card"><svg aria-hidden="true" fill="var(--grain)"><use href="#sunny"/></svg><h3>Joy first, numbers on request</h3><p>Today shows no calorie count. When you pick a portion you see its energy and nutrients, and your daily numbers live in Insights.</p></div>
<div class="card"><svg aria-hidden="true" fill="var(--fruit)"><use href="#blossom"/></svg><h3>Never punish</h3><p>No streaks, no red, no “over”. Rest days are part of the design.</p></div>
<div class="card"><svg aria-hidden="true" fill="var(--prot)"><use href="#pebble"/></svg><h3>Shapes carry meaning</h3><p>Every food group has a shape and a color, so the picture never relies on color alone.</p></div>
<div class="card"><svg aria-hidden="true" fill="var(--dairy)"><use href="#puff"/></svg><h3>Yours alone</h3><p>Everything stays on your iPhone. No account, no analytics, no tracking.</p></div>
</div>'''),
 ('promise', 'The promise', '''<p>Nouri is free, with no ads, no tracking and no subscriptions. There is no paid tier and nothing locked. The full source code is public on <a href="''' + GH + '''">GitHub</a> under the MIT license, so anyone can read exactly what the app does, and doesn’t do, with their data.</p>'''),
 ('numbers', 'Where the numbers come from', '''<p>When Nouri does show numbers, they come from public sources, and the app tells you which:</p>
<ul>
<li><b>Foods and portions:</b> USDA Food and Nutrient Database for Dietary Studies (FNDDS), public domain.</li>
<li><b>Daily food-group amounts:</b> Dietary Guidelines for Americans, 2025–2030. The Mediterranean and Vegetarian patterns follow the 2020–2025 edition.</li>
<li><b>DASH:</b> the National Heart, Lung, and Blood Institute’s DASH eating plan.</li>
<li><b>Daily energy:</b> National Academies, Dietary Reference Intakes for Energy (2023).</li>
<li><b>Paleo and Keto:</b> Nouri’s own adaptations, labelled as such in the app. They aren’t official patterns.</li>
</ul>
<p>Nouri is not a medical device. Please read the <a href="/terms/#notice">Important Notice &amp; Disclaimer</a>.</p>'''),
 ('cyclebyte', 'Made by Cyclebyte LLC', '''<p>Nouri was designed and built by Cyclebyte LLC, as an independent project to show what thoughtful software engineering and design can look like.</p>
<p>If you like this app, we’d love to hear from you, and we can build something for you too: an app, a website, or the tools behind them, made with the same care.</p>
<div class="ctas" style="margin-top:24px"><a class="btn dark" href="''' + GH + '''/issues/new?title=Hello%20from%20the%20Nouri%20website">Say hello on GitHub</a><a class="btn ghost" href="''' + GH + '''"><svg aria-hidden="true"><use href="#gh"/></svg>See the code</a></div>'''),
 ('credits', 'Credits', '''<ul>
<li>Display type: Bricolage Grotesque, by The Bricolage Grotesque Project Authors, under the SIL Open Font License 1.1.</li>
<li>Food data: USDA FNDDS and FPED, public domain.</li>
<li>Everything else, including the food shapes and Pip, was made for Nouri.</li>
</ul>'''),
]
write('about/index.html',
      head('About Nouri', 'Why Nouri celebrates food instead of counting it, where its numbers come from, and who made it: Cyclebyte LLC.', '/about/')
      + nav('/about/') + '<main id="main">\n'
      + page_head('A love letter to food.', 'Nouri is a food journal that helps you enjoy what you eat, made by Cyclebyte LLC.', 'pip', 'none', 'var(--butter)')
      + doc(about) + '</main>\n' + FOOT)

# ---------- Privacy ----------
priv = [
 ('short', 'The short version', '<div class="card"><p>Nouri doesn’t collect, sell or share your data. There’s no account, no sign-in, no ads, no analytics and no tracking. Everything you log stays on your iPhone.</p></div>'),
 ('device', 'What stays on your iPhone', '<p>Your meals, foods, notes, meal photos, water, favorites, My foods, profile (age, sex, height, weight, activity and plan) and settings are stored only on this device. Nouri’s usage log, which you can see in Me, is kept on the device too and is never sent anywhere.</p>'),
 ('camera', 'Camera and photos', '<p>Nouri asks for the camera or your photo library only when you choose to add a meal photo. Photos are kept inside Nouri on this iPhone. You can remove old photos in Me at any time.</p>'),
 ('reminders', 'Reminders', '<p>Meal and water reminders are local notifications scheduled on your iPhone. No server is involved.</p>'),
 ('exports', 'Exports and backups', '<p>A PDF or backup file is made only when you ask, and goes only where you send it with the share sheet. Once you share it, it’s handled by whatever app or person you gave it to. Temporary export files are cleared the next time Nouri opens.</p>'),
 ('online', 'Going online', '<p>Nouri works offline. It opens the internet only when you tap something that says so: a Learn video (which plays on YouTube, under Google’s privacy policy) or a link in About (which opens in Safari).</p>'),
 ('health', 'Health data', '<p>Nouri doesn’t read from or write to Apple Health.</p>'),
 ('deleting', 'Deleting your data', '<p>Me → Erase everything removes all meals, water, favorites, My foods and your profile from Nouri. Deleting the app also removes everything it stored.</p>'),
 ('children', 'Children', '<p>Nouri is intended for adults aged 18 and older and isn’t directed to children.</p>'),
 ('website', 'This website', '<p>This website uses no cookies, analytics, advertising or tracking, and it runs no scripts. It’s hosted on Microsoft Azure Static Web Apps. Like any web host, Azure processes technical information such as your IP address and browser details to deliver pages and keep the service secure, under Microsoft’s privacy statement. Links to GitHub, YouTube or the App Store take you to those sites, under their own policies.</p>'),
 ('changes', 'Changes', '<p>If this policy changes, the new version will ship with an app update and show a new effective date here.</p>'),
 ('contact', 'Contact', '<p>Questions about privacy: <a href="/about/#cyclebyte">nouri.cyclebyte.dev/about</a></p>'),
]
write('privacy/index.html',
      head('Privacy policy · Nouri', 'Nouri doesn’t collect, sell or share your data. No account, no ads, no analytics and no tracking. Everything you log stays on your iPhone.', '/privacy/')
      + nav('/privacy/') + '<main id="main">\n'
      + page_head('Privacy policy', 'Nouri doesn’t collect your data. This page explains exactly what stays on your iPhone, and the few times Nouri goes online.', 'puff', 'var(--dairy)', 'var(--lav)', 'Effective December 11, 2026 · Cyclebyte LLC · The same text Nouri shows in Me → Privacy, plus a note about this website.')
      + doc(priv) + '</main>\n' + FOOT)

# ---------- Terms ----------
notice = [
 "Nouri is a free, independently developed software project created to demonstrate software engineering, design, and food visualization capabilities. It is provided for general informational, educational, and recreational purposes only.",
 "Nouri is not intended to be used as a medical device, clinical tool, or substitute for professional medical, nutritional, or dietary advice. It is not intended to diagnose, treat, monitor, cure, or prevent any medical condition.",
 "Nouri’s nutritional information, calorie estimates, dietary reference values, hydration estimates, portion calculations, and insights, as well as Pip’s responses, may be inaccurate, incomplete, outdated, or unsuitable for your individual circumstances.",
 "Do not rely on Nouri to make medical or personal dietary decisions. Consult a qualified healthcare professional, such as a doctor or registered dietitian, before making significant changes to your diet, nutrition, or hydration, particularly if you are pregnant or breastfeeding, have a medical condition or eating disorder, or take medication.",
 "Nouri is intended exclusively for adults aged 18 and older.",
 "Nouri is provided “AS IS” and “AS AVAILABLE,” without warranties of any kind, express or implied, to the maximum extent permitted by applicable law.",
 "To the maximum extent permitted by applicable law, Cyclebyte LLC, its developers, and contributors disclaim liability for damages, losses, injuries, or adverse outcomes arising from the use of or reliance upon Nouri or its content.",
 "Nothing in this notice excludes or limits liability or consumer rights that cannot lawfully be excluded or limited.",
 "In a medical emergency, contact your local emergency services.",
]
# guard: the notice must match docs/DISCLAIMER.md word for word
disc = open(ROOT + 'docs/DISCLAIMER.md').read()
for p in notice:
    assert p in disc, p
terms = [
 ('notice', 'Important Notice & Disclaimer', '<div class="card notice">' + ''.join(f'<p>{html.escape(p)}</p>' for p in notice).replace('<p>', '<p>', 1) + '</div>'),
 ('license', 'The app and its license', f'''<p>Nouri is free. Its source code is published on <a href="{GH}">GitHub</a> under the <a href="{GH}/blob/main/LICENSE">MIT License</a>, © 2026 Cyclebyte LLC. The Bricolage Grotesque font is used under the SIL Open Font License 1.1, and USDA food data is in the public domain.</p>
<p>When you download Nouri from the App Store, Apple’s standard Licensed Application End User License Agreement also applies to the copy installed on your device.</p>'''),
 ('website', 'This website', '''<p>This website gives information about Nouri. It’s provided “as is”, and the Important Notice &amp; Disclaimer above applies to it too. How this site handles information is described in the <a href="/privacy/#website">privacy policy</a>.</p>
<p>Nouri and Cyclebyte are names of Cyclebyte LLC. Apple, iPhone and App Store are trademarks of Apple Inc. YouTube is a trademark of Google LLC.</p>'''),
 ('changes', 'Changes', '<p>If these terms change, the new version will be posted on this page with a new effective date.</p>'),
 ('contact', 'Contact', '<p>Questions about these terms: <a href="/about/#cyclebyte">nouri.cyclebyte.dev/about</a></p>'),
]
write('terms/index.html',
      head('Terms of use · Nouri', 'Nouri’s Important Notice & Disclaimer and terms of use. Nouri is not a medical device and is intended for adults 18 and older.', '/terms/')
      + nav('/terms/') + '<main id="main">\n'
      + page_head('Terms of use', 'Nouri is free and open source, made for curiosity and joy. Please read this notice before you rely on anything it shows.', 'pebble', 'var(--prot)', 'var(--peri)', 'Effective December 11, 2026 · Cyclebyte LLC')
      + doc(terms) + '</main>\n' + FOOT)

# ---------- Support ----------
def qa(q, *ps):
    return '<details><summary>' + html.escape(q) + '</summary><div>' + ''.join(f'<p>{p}</p>' for p in ps) + '</div></details>\n'
faq = [
 ('start', 'Getting started', qa('What do I need to use Nouri?', 'An iPhone running iOS 17 or later. Nouri is free, and there’s nothing to buy inside it.')
  + qa('Do I need an account?', 'No. Open the app and start. There’s nothing to sign up for.')
  + qa('Does Nouri work offline?', 'Yes, completely. It only goes online when you tap a Learn video, which plays on YouTube, or a link in About, which opens in Safari.')
  + qa('Who is Nouri for?', 'Adults aged 18 and older who’d like a kinder way to notice what they eat. Nouri isn’t a medical tool. If you have a medical condition, an eating disorder, or you’re pregnant or breastfeeding, please talk with a doctor or registered dietitian.')),
 ('logging', 'Logging meals', qa('How do I log a meal?', 'On Today, tap Add. Search for a food, take or pick a photo and tag what’s in it, or just describe the meal in your own words. Choose a portion and save, and the shapes land on your plate.')
  + qa('I can’t find a food. Can I add my own?', 'Yes. Me → My foods lets you add a food from its package label: a name, what it’s mostly made of, a serving, and optionally calories, saturated fat and added sugars. Your foods show first in search.')
  + qa('How do I fix or remove a meal?', 'Right after saving, the banner offers Undo. Later, open the meal from Today or the Diary to change foods and amounts, swap the photo, record leftovers, or remove it.')
  + qa('I skipped a meal. Should I log it?', 'Only if you like. Choose Didn’t eat from the meal’s menu and it’s marked gently, without any fuss.')
  + qa('Can I save meals I eat often?', 'Yes. Save a meal or your basket as a favorite or recipe, and your usual meals appear on Today as one-tap chips. Manage them in Me → Favorites and recipes.')),
 ('plan', 'Your plan', qa('How are my daily amounts worked out?', 'Fill in Me → About you and choose a plan. Food-group amounts follow the Dietary Guidelines for Americans 2025–2030, and daily energy uses the National Academies’ 2023 equations. Until your profile is complete, Nouri uses general amounts based on 2,000 calories a day.')
  + qa('Which eating patterns can I choose?', 'Dietary Guidelines (the default), Mediterranean, Vegetarian, DASH, Paleo and Keto. Paleo and Keto are Nouri’s own adaptations, not official patterns. You can also set an optional eating window of 12, 10 or 8 hours.')
  + qa('Why can’t I enter an age under 18?', 'Nouri is made for adults, and the energy equations it uses are adult equations.')
  + qa('Where do I see calories?', 'For one food, on its portion screen as you choose how much, where energy shows in kcal with its nutrients. For the whole day, in Insights. Nouri keeps numbers off Today on purpose, so the day stays about the food.')),
 ('pip', 'Pip', qa('Who is Pip?', 'Pip is the small companion at the edge of your plate. Tap Pip for a kind word, or ask about today’s plate with Ask Pip about today on Today (or long-press Pip). Pip is never sad and never scolds.')
  + qa('Can I change or hide Pip?', 'Yes. In Me → Look and feel, Pip’s look lets you pick a character, Puff, Blossom, Heart or Pebble, each with its own voice, and a color. Turn off Show Pip in the same place to hide Pip; the app still works the same.')),
 ('data', 'Your data', qa('How do I back up my data or move to a new iPhone?', 'Me → Your data → Export everything (JSON) makes a backup file you can save to Files or send to yourself. On the new iPhone, use Me → Your data → Restore from a backup. Nouri checks the file and shows exactly what will change before restoring. You can also turn on backup reminders.')
  + qa('Can I print or share my meal history?', 'Me → Your data → Export meal history (PDF) makes a PDF of every logged meal that you can share with anyone you choose, such as your dietitian.')
  + qa('How do I delete everything?', 'Me → Erase everything removes all meals, water, favorites, My foods and your profile. Deleting the app removes everything too.')
  + qa('Does Nouri use Apple Health?', 'No. Nouri doesn’t read from or write to Apple Health.')
  + qa('Is anything sent to Cyclebyte?', 'No. Nouri has no servers, no analytics and no tracking. Read the full <a href="/privacy/">privacy policy</a>.')),
 ('contact', 'Still need help?', f'''<p>Found a bug or have an idea? Nouri is open source, so you can <a href="{GH}/issues/new">open an issue on GitHub</a>, or <a href="{GH}/issues">see what others have reported</a>. Please don’t include personal health details in a public issue.</p>
<p>Nouri can’t offer medical or dietary advice. For that, please speak with a doctor or registered dietitian. In a medical emergency, contact your local emergency services.</p>'''),
]
write('support/index.html',
      head('Support · Nouri', 'Answers to common questions about Nouri: logging meals, your plan, Pip, backups and privacy.', '/support/')
      + nav('/support/') + '<main id="main">\n'
      + page_head('How can we help?', 'Quick answers about logging, your plan, Pip and your data.', 'clover', 'var(--veg)', 'var(--veg)')
      + doc(faq, cls='prose faq') + '</main>\n' + FOOT)

# ---------- Accessibility ----------
a11y = [
 ('short', 'The short version', '<div class="card"><p>Nouri should be a pleasure for everyone who loves food. The app works with VoiceOver, grows with your text size, honors Reduce Motion, and never relies on color alone. This website is plain, script-free HTML that works with screen readers, keyboards and zoom.</p></div>'),
 ('seeing', 'Seeing the plate', '''<ul>
<li><b>Shape and color, together.</b> Every food group has its own shape as well as its own color, so the plate makes sense without telling colors apart.</li>
<li><b>Readable contrast.</b> Body text meets at least 4.5 : 1 against its background. Text on a colored shape uses that shape’s own deeper ink, never pale text on cream.</li>
<li><b>Text that grows.</b> Nouri follows your iPhone’s text size, up to the largest accessibility sizes. At those sizes the plate makes room and the meal list comes first, and buttons wrap their labels instead of cutting them off.</li>
<li><b>Light or dark.</b> Choose Light, Dark (the “evening plate”) or match your iPhone in Me → Look and feel → Appearance.</li>
</ul>'''),
 ('voiceover', 'VoiceOver', '''<ul>
<li><b>The plate in words.</b> VoiceOver describes what’s on today’s plate, such as “fruit, grains, a little dairy”, rather than reading out shapes.</li>
<li><b>Labels and hints</b> on buttons, shapes, charts and controls, with decorative art hidden so it doesn’t get in the way.</li>
<li><b>Gestures have alternatives.</b> Long-presses and taps on Pip, the water button and photo tags are also available as VoiceOver actions. The portion dial can be adjusted by swiping up or down.</li>
<li><b>Spoken updates.</b> Pip’s answers, a glass of water and the celebration after a meal are announced, so you don’t miss what changed.</li>
<li><b>More time.</b> The banner with Undo after you save a meal stays about twice as long when VoiceOver is on.</li>
</ul>'''),
 ('motion', 'Motion and touch', '''<ul>
<li><b>Reduce Motion.</b> With Reduce Motion on in iPhone Settings, morphs and the gooey transition become short crossfades, the background hills stop, and shapes stop breathing.</li>
<li><b>Nothing fast.</b> Nothing loops faster than once every four seconds, and nothing flashes.</li>
<li><b>Haptics you control.</b> Turn them off in Me → Look and feel → Haptics. Nouri never uses a warning or error buzz about food.</li>
</ul>'''),
 ('calm', 'A calmer Today', '''<p>Some people prefer fewer things on screen. In Me → Look and feel you can:</p>
<ul>
<li>turn on <b>Simpler Today</b>, which leaves just the plate and the Add button,</li>
<li>hide Pip with <b>Show Pip</b>, or keep Pip but turn off <b>Pip daydreams</b>,</li>
<li>hide water with <b>Show water</b>.</li>
</ul>
<p>Reminders can be paused at any time, and Nouri never uses streaks, red marks or the word “over”.</p>'''),
 ('website', 'This website', '''<ul>
<li>Semantic HTML with landmarks, headings in order, and a “Skip to content” link.</li>
<li>Everything works with a keyboard, with a clearly visible focus outline.</li>
<li>Screenshots have text descriptions. Decorative shapes are hidden from screen readers.</li>
<li>No JavaScript, no pop-ups, no autoplaying media. Pages reflow when you zoom or enlarge text.</li>
<li>Animations stop when your device asks for reduced motion.</li>
</ul>'''),
 ('standard', 'Our goal and known limits', '''<p>We aim to meet the Web Content Accessibility Guidelines (WCAG) 2.2 at level AA on this website, and Apple’s accessibility guidance in the app. Nouri hasn’t had an independent accessibility audit yet, so there may be things we’ve missed.</p>
<p>Known limits today:</p>
<ul>
<li>Learn videos play on YouTube, so captions and the player’s accessibility depend on YouTube.</li>
<li>On Today, the short prompt inside an empty plate stops growing at the very largest text sizes so it fits in the circle. VoiceOver reads it in full.</li>
</ul>'''),
 ('feedback', 'Tell us what doesn’t work', '''<p>If something in Nouri or on this site is hard to use with your setup, we want to know. Please email <a href="mailto:support@cyclebyte.dev?subject=Nouri%20accessibility">support@cyclebyte.dev</a> and tell us what you were trying to do, your device and iOS version, and any assistive technology you use. There’s no need to include personal health details.</p>'''),
]
write('accessibility/index.html',
      head('Accessibility · Nouri', 'How Nouri works with VoiceOver, larger text, Reduce Motion and more, how this website is built to be accessible, and how to tell us what doesn’t work.', '/accessibility/')
      + nav('/accessibility/') + '<main id="main">\n'
      + page_head('Made for everyone who loves food.', 'How Nouri works with VoiceOver, larger text and Reduce Motion, and what we’re still working on.', 'blossom', 'var(--fruit)', 'var(--blush)', 'Updated December 13, 2026 · Cyclebyte LLC')
      + doc(a11y) + '</main>\n' + FOOT)

exec(open(D + 'built.py').read())

# ---------- 404 ----------
write('404.html',
      head('Page not found · Nouri', 'This page isn’t on the menu.', '/404.html', '<meta name="robots" content="noindex">\n')
      + nav('') + f'''<main id="main" class="band lost"><div class="wrap">
<svg class="breathe" viewBox="0 0 100 100" aria-hidden="true"><use href="#pip"/></svg>
<h1 style="font-size:clamp(40px,6vw,72px)">This page isn’t on the menu.</h1>
<p class="lede" style="margin:18px auto 0">It may have moved, or the link may have a typo.</p>
<div class="ctas"><a class="btn dark" href="/">Back to Nouri</a><a class="btn ghost" href="/support/">Get help</a></div>
</div></main>
''' + FOOT)

# ---------- CSS, sitemap, robots, config ----------
css = open(D + 'base.css').read() + open(D + 'extra.css').read()
for old in glob.glob(OUT + 'assets/site*.css'):
    os.remove(old)
write('assets/site.css', css)
pages = ['/', '/about/', '/how-it-was-built/', '/privacy/', '/terms/', '/support/', '/accessibility/']
write('sitemap.xml', '<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n'
      + ''.join(f'  <url><loc>{SITE}{p}</loc><lastmod>2026-12-11</lastmod></url>\n' for p in pages) + '</urlset>\n')
write('robots.txt', f'User-agent: *\nAllow: /\n\nSitemap: {SITE}/sitemap.xml\n')
cfg = {
  "trailingSlash": "auto",
  "navigationFallback": None,
  "responseOverrides": {"404": {"rewrite": "/404.html", "statusCode": 404}},
  "globalHeaders": {
    "Content-Security-Policy": "default-src 'none'; img-src 'self' data:; style-src 'self' 'unsafe-inline'; font-src 'self'; manifest-src 'self'; base-uri 'none'; form-action 'none'; frame-ancestors 'none'",
    "X-Content-Type-Options": "nosniff",
    "Referrer-Policy": "strict-origin-when-cross-origin",
    "Permissions-Policy": "camera=(), microphone=(), geolocation=(), interest-cohort=()",
    "X-Frame-Options": "DENY"
  },
  "routes": [
    {"route": "/assets/*", "headers": {"Cache-Control": "public, max-age=31536000, immutable"}},
    {"route": "/index.html", "redirect": "/", "statusCode": 301}
  ],
  "mimeTypes": {".woff2": "font/woff2", ".webp": "image/webp"}
}
del cfg["navigationFallback"]
write('staticwebapp.config.json', json.dumps(cfg, indent=2) + '\n')
print('ok')

# ---------- content-hashed asset names ----------
# Each asset's name carries the first 8 hex digits of its MD5, so a changed file gets a new URL and
# browsers fetch it at once, while unchanged files stay cached for a year.
import hashlib, glob
A = OUT + 'assets/'
HASHED = re.compile(r'\.[0-9a-f]{8}(\.[a-z0-9]+)$')

def base(rel):
    return HASHED.sub(r'\1', rel)

def fingerprint(rel_now):
    data = open(A + rel_now, 'rb').read()
    b = base(rel_now)
    stem, ext = os.path.splitext(b)
    new = f'{stem}.{hashlib.md5(data).hexdigest()[:8]}{ext}'
    if new != rel_now:
        os.rename(A + rel_now, A + new)
    return b, new

def rewrite(paths, mapping):
    for p in paths:
        s = open(p).read()
        for b, new in mapping.items():
            stem, ext = os.path.splitext(b)
            s = re.sub(r'/assets/' + re.escape(stem) + r'(?:\.[0-9a-f]{8})?' + re.escape(ext), '/assets/' + new, s)
        open(p, 'w').write(s)

def current(pattern):
    return [os.path.relpath(p, A) for p in glob.glob(A + pattern)]

first = dict(fingerprint(r) for r in current('bricolage*.woff2') + current('og*.png') + current('shots/*.webp'))
css_now = current('site*.css')[0]
rewrite([A + css_now], first)
b, new = fingerprint(css_now)
mapping = dict(first); mapping[b] = new
html_files = [p for p in glob.glob(OUT + '**/*.html', recursive=True)]
rewrite(html_files, mapping)
print('hashed', len(mapping), 'assets')
