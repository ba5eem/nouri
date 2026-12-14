# ---------- How it was built ----------
# Figures measured on December 11, 2026 from the git history, GitHub issues, CI runs and the session log.
ISSUES_CLOSED = int(os.environ.get('NOURI_ISSUES_CLOSED', '115'))

stats = [
    ('7 days', 'from the rebuild proposal to the app and this site, December 5–11, 2026'),
    ('9', 'rounds of design direction, plus a research phase, before any Swift was written'),
    ('49', 'prompts from the developer: about 7,400 words of direction, review and feedback'),
    (f'{ISSUES_CLOSED}', 'GitHub issues resolved, each closed with a note on what changed'),
    ('11,500', 'lines of Swift across 66 app files, plus 2,000 lines of tests'),
    ('141 + 6', 'unit tests and UI screenshot tests, run on every change'),
    ('27', 'CI runs on macOS: 3.7 hours of simulator builds and tests'),
    ('0', 'third-party dependencies, servers, accounts or trackers'),
]
spec = '<div class="spec">' + ''.join(f'<div><b>{a}</b><span>{b}</span></div>' for a, b in stats) + '</div>'

timeline = [
    ('2025–26', 'v1', 'Portion Size', 'A food-logging web app (a Next.js PWA) built for the University of Hawaiʻi Cancer Center. 50 commits from August 2025 to February 2026, and the foundation everything here grew from.'),
    ('Dec 5', 'plan', 'The rebuild proposal', 'An audit of the original: what it does, what it must keep, and how a native iPhone app could be ten times better. That audit became docs/REQUIREMENTS.md: 36 capabilities that every later change is checked against.'),
    ('Dec 6–7', 'design', 'Nine rounds of design', 'A weekend of rethinking, then a complete reset. Nine rounds of direction, from colorful fruit-and-vegetable studies to ten ideas drawn from film and art, were reviewed and mostly rejected. Then came a research phase on what makes the best consumer apps feel crafted. The result: the food-shape grammar, Pip, the palette and eight approved mockups (docs/DESIGN.md).'),
    ('Dec 7', 'build', 'The native app', 'Nouri rebuilt from scratch in Swift and SwiftUI, with no dependencies and fully offline. The developer built it in Xcode the same morning and started testing on an iPhone.'),
    ('Dec 7–11', 'review', 'Fourteen rounds of review', 'Every build tested on a real iPhone. Each piece of feedback became a labelled GitHub issue, then a fix with tests, then a closing note on what changed.'),
    ('Dec 11', 'test', 'Screenshot tests in CI', 'XCUITest journeys that log a meal, ask Pip and tour every tab in light, dark and large text. Every push builds the app on macOS, runs the suite and saves the screenshots for review.'),
    ('Dec 11', 'ship', 'This website', 'A mockup approved first, then plain HTML and CSS with no JavaScript, deployed to Azure Static Web Apps by GitHub Actions.'),
    ('Dec 13', 'audit', 'A security audit', 'Before launch, the app’s code was read for security defects, unit by unit, and every finding was checked twice. All nine were low severity, and each became an issue, a fix and a test.'),
    ('Dec 14', 'launch', 'On the App Store', 'Nouri 1.0 went live on the App Store, free, with the screenshots CI took on the largest iPhone.'),
]
tl = '<ol class="log">' + ''.join(
    f'<li><time>{d}</time><code>{k}</code><div><h3>{html.escape(a)}</h3><p>{html.escape(b)}</p></div></li>' for d, k, a, b in timeline) + '</ol>'

compare = [
    ('Platform', 'Web app (PWA)', 'Native iPhone app, iOS 17+'),
    ('Built with', 'Next.js, React, Radix UI, Tailwind', 'Swift, SwiftUI, SwiftData'),
    ('Eating patterns', 'MyPlate, Mediterranean', 'Six patterns, plus eating windows'),
    ('Daily amounts', 'USDA MyPlate tables', 'Dietary Guidelines 2025–2030'),
    ('Daily energy', 'DRI equations (2005)', 'National Academies equations (2023)'),
    ('Look and feel', 'Standard UI components', 'Its own identity: food shapes, a plate and Pip'),
    ('Your data', 'Online, through a research API', 'Offline, on your iPhone, with backup and restore'),
    ('Testing', 'Playwright end-to-end tests', '141 unit tests and UI screenshot tests in CI'),
]
table = '<div class="scroll"><table class="vs"><thead><tr><th></th><th>Portion Size (v1)</th><th>Nouri (v2)</th></tr></thead><tbody>' + ''.join(
    f'<tr><th scope="row">{a}</th><td>{b}</td><td>{c}</td></tr>' for a, b, c in compare) + '</tbody></table></div>'

features = [
    ('sunny', 'var(--grain)', 'Logging', ['Photo tagging: tap each food in a photo', 'Describe a meal in your own words', '6,752 USDA foods with typo-tolerant search', 'Portions in quarter steps, or grams', 'Leftovers, per meal or per food', 'My foods from a package label', 'Favorites and recipes with servings', 'Undo after every save']),
    ('pebble', 'var(--prot)', 'Your plan', ['Six eating patterns: Dietary Guidelines, Mediterranean, Vegetarian, DASH, Paleo, Keto', 'Eating windows of 12, 10 or 8 hours', 'National Academies 2023 energy equations', 'Pregnancy and breastfeeding life stages', 'Weight goals', 'Metric or US units']),
    ('clover', 'var(--veg)', 'Insights', ['Five food groups against your amounts', 'Saturated fat and added sugar limits', 'Trend chart and history', 'Tap a group to see the foods behind it', 'Kind weekly observations, never a missed target']),
    ('puff', 'var(--dairy)', 'Pip and the day', ['Four characters, each with its own voice', 'Ask Pip: seven questions about today', 'Water, celebrated rather than measured', 'Meal and water reminders', '13 Learn videos and a tutorial']),
    ('blossom', 'var(--fruit)', 'Your data', ['Fully offline, no account', 'PDF export and full JSON backup', 'Restore with a preview of every change', 'Settings lock: PBKDF2 in the Keychain', 'On-device usage log', 'Erase everything in one tap']),
    ('drop', 'var(--papaya)', 'Craft', ['Dynamic Type up to the largest sizes', 'VoiceOver labels and actions', 'Reduce Motion respected', 'Dark mode, the "evening plate"', 'Haptics you can turn off']),
]
feat = '<div class="feat">' + ''.join(
    f'<div class="card"><svg aria-hidden="true" fill="{c}"><use href="#{s}"/></svg><h3>{n}</h3><ul>' + ''.join(f'<li>{html.escape(x)}</li>' for x in xs) + '</ul></div>'
    for s, c, n, xs in features) + '</div>'

stack = [
    ('The app', ['Swift 5', 'SwiftUI', 'SwiftData', 'Observation', 'Swift Charts', 'PhotosUI', 'UserNotifications', 'CryptoKit', 'CommonCrypto', 'Keychain']),
    ('Testing', ['XCTest', 'XCUITest', 'GitHub Actions', 'macOS 15', 'Xcode 16', 'iOS Simulator']),
    ('Data', ['USDA FNDDS', 'USDA FPED', 'DGA 2025–2030', 'NHLBI DASH', 'DRI Energy 2023', 'Python build scripts']),
    ('This site', ['HTML', 'CSS', 'No JavaScript', 'Azure Static Web Apps', 'Bricolage Grotesque']),
    ('Process', ['GitHub Issues', 'Labels and priorities', 'docs/REQUIREMENTS.md', 'docs/DESIGN.md', 'Claude Code']),
]
stk = '<div class="stack">' + ''.join(
    f'<div><h3>{n}</h3><p class="chips">' + ''.join(f'<span>{html.escape(x)}</span>' for x in xs) + '</p></div>' for n, xs in stack) + '</div>'

code = '''<figure class="code"><figcaption>Nouri/Model/MyPlateCalculator.swift</figcaption><pre><code><i>/// Estimated Energy Requirement for adults 19 and older, National Academies,</i>
<i>/// Dietary Reference Intakes for Energy (2023).</i>
<b>static func</b> adultEnergy(age: <u>Int</u>, female: <u>Bool</u>, cm: <u>Double</u>, kg: <u>Double</u>,
                        activity: <u>Activity</u>) -&gt; <u>Double</u>? {
    <b>let</b> c: (<u>Double</u>, <u>Double</u>, <u>Double</u>, <u>Double</u>)  <i>// intercept, age, height, weight</i>
    <b>switch</b> (female, activity) {
    <b>case</b> (<b>false</b>, .lessThan30):      c = (<s>753.07</s>, <s>10.83</s>, <s>6.50</s>, <s>14.10</s>)
    <b>case</b> (<b>false</b>, .between30And60): c = (<s>581.47</s>, <s>10.83</s>, <s>8.30</s>, <s>14.94</s>)
    <i>// … six more fitted equations, one per sex and activity level</i>
    }
    <b>let</b> value = c.0 - c.1 * <u>Double</u>(age) + c.2 * cm + c.3 * kg
    <b>return</b> value.isFinite ? value : <b>nil</b>
}</code></pre></figure>'''


# ---------- The security audit (December 13, 2026, at commit f98dec8) ----------
AUDIT_FIX = '7dbe0bc'
funnel = [
    ('12', 'units', 'of related files, each read end to end by its own reviewer'),
    ('9', 'findings', 'reported, each with the source lines that prove it'),
    ('9', 'confirmed', 'by a second, independent check of every one'),
    ('0', 'high or critical', 'every finding was low severity'),
    ('9', 'fixed', 'in eight issues, each with a regression test'),
]
fn = '<ol class="funnel">' + ''.join(
    f'<li><b>{n}</b><span><em>{h}</em> {html.escape(t)}</span></li>' for n, h, t in funnel) + '</ol>'

findings = [
    (144, 'Settings lock', 'Quitting the app reset the wait after wrong passwords.', 'The wrong tries and the wait are stored, and no wait runs past 15 minutes.'),
    (145, 'Settings lock', 'A Keychain that couldn’t be read at launch looked like no password.', 'An unreadable Keychain now keeps settings locked.'),
    (146, 'Restore', 'A backup file of any size was read into memory.', 'Size and record limits are checked before anything is read.'),
    (147, 'Restore', 'A date with a huge year could overflow and crash.', 'Years are range-checked before any arithmetic.'),
    (148, 'Restore', 'A crafted My foods ID could break later restores.', 'IDs must sit in their own safe range.'),
    (149, 'Restore', 'Restored photos weren’t checked to be images.', 'Each one must be a real image, and big ones are redrawn small.'),
    (150, 'Restore', 'The preview redid a slow comparison on every redraw.', 'Matching is indexed and runs once.'),
    (151, 'Photos', 'Library photos were decoded at full size.', 'They are read at no more than 2048 pixels.'),
]
tick = '<svg viewBox="0 0 20 20" aria-hidden="true"><path d="M4.5 10.5l3.6 3.4 7.4-8.3" fill="none" stroke="currentColor" stroke-width="2.6" stroke-linecap="round" stroke-linejoin="round"/></svg>'
ledger = ('<h3 class="ledger-title" id="findings-title">The findings, from the audit report to the fix</h3><table class="ledger" aria-labelledby="findings-title">'
    '<thead><tr><th scope="col">Issue</th><th scope="col">Where</th><th scope="col">What could go wrong</th><th scope="col">The fix</th><th scope="col">Status</th></tr></thead><tbody>'
    + ''.join(f'<tr><th scope="row"><a href="{GH}/issues/{n}">#{n}</a></th><td data-k="Where">{w}</td><td data-k="What could go wrong">{html.escape(a)}</td><td data-k="The fix">{html.escape(b)}</td>'
              f'<td data-k="Status"><span class="sev">Low</span><span class="ok">{tick}Fixed</span></td></tr>' for n, w, a, b in findings)
    + '</tbody></table>')

steps = [
    ('Split', 'The code was divided into twelve units of related files: the settings lock, backup and restore, photos, the meal log, and so on.'),
    ('Read', 'A separate reviewer read each unit completely, looking for a real boundary an attacker could cross, not a style checklist.'),
    ('Check', 'Every finding went to a second checker that hadn’t seen the first one’s reasoning. All nine held up.'),
    ('Connect', 'A cross-unit pass followed the open questions between units. It found nothing new.'),
    ('Fix', 'Each finding became a GitHub issue, then a fix with a test, then a note on what changed.'),
]
st = '<ol class="steps">' + ''.join(f'<li><h3>{a}</h3><p>{html.escape(b)}</p></li>' for a, b in steps) + '</ol>'

audit_html = f"""<div class="vault"><svg class="vault-shape" aria-hidden="true"><use href="#pebble"/></svg>
<p class="vault-lede">Before launch, Nouri’s code was audited for security defects. It was run with Claude Code and reviewed by Cyclebyte, the same way the app was built.</p>
{fn}
</div>
<p>Nouri keeps your diary on your iPhone, with no servers or accounts. That rules out a whole category of attacks, so the audit looked at what is left: the settings lock, backups and restores, and photos. A backup file is the one thing that comes into Nouri from outside, so most findings were there.</p>
{st}
{ledger}
<p class="small">The audit read the source; it didn’t run attacks against a live system, because Nouri has none, and it isn’t a substitute for an outside penetration test. Nouri has no third-party dependencies, so there were no packages to check. The fixes are in <a href="{GH}/commit/{AUDIT_FIX}">one commit</a>, and the issues are public.</p>"""

built = [
 ('numbers', 'The numbers', '<p>Measured on December 11, 2026 from the repository, its issues, its CI runs and the development log.</p>' + spec),
 ('story', 'The story', tl),
 ('deliberate', 'Deliberate, not vibe-coded', '''<p>Nouri was built with Claude Code as a pair programmer, directed and reviewed at every step by Cyclebyte. What made it work wasn’t speed. It was the process around it:</p>
<ul class="rules">
<li><b>A written contract.</b> docs/REQUIREMENTS.md lists the 36 capabilities carried over from Portion Size. It’s read before every change, and no change may drop one.</li>
<li><b>A written design.</b> docs/DESIGN.md defines the shape grammar, palette, type scale, motion and contrast rules, each checked against WCAG.</li>
<li><b>An issue for everything.</b> Every bug and idea became a labelled GitHub issue, fixed in a commit that names it, then closed with a note on what changed.</li>
<li><b>Real sources.</b> The nutrition math comes from the published guidelines, downloaded and read, not remembered. The code cites the source of every formula.</li>
<li><b>Tests, then eyes.</b> 141 unit tests guard the math and the data, UI tests photograph every screen in light, dark and large text, and the developer tests each build on an iPhone.</li>
</ul>''' + code),
 ('audit', 'Audited before launch', audit_html),
 ('v2', 'Version two', '''<p>Nouri is the second version of <b>Portion Size</b>, a food-logging web app first built for the University of Hawaiʻi Cancer Center. Nouri keeps everything the original could do and reimagines it as a native app, with a new identity and many new features.</p>''' + table + '<p class="small">Nouri is an independent creative project by Cyclebyte LLC. It isn’t affiliated with or endorsed by the University of Hawaiʻi.</p>'),
 ('features', 'What’s inside', feat),
 ('stack', 'The stack', stk + f'<p style="margin-top:24px">All of it is open source. <a href="{GH}">Read the code on GitHub</a>.</p>'),
]
write('how-it-was-built/index.html',
      head('How Nouri was built', 'How Nouri was made: nine rounds of design, a native SwiftUI rebuild of Portion Size, more than 100 GitHub issues resolved, 141 unit tests and CI on every change.', '/how-it-was-built/')
      + nav('/how-it-was-built/') + '<main id="main" class="nerd">\n'
      + page_head('How Nouri was built', 'A week of deliberate work: research, nine rounds of design, a native rebuild of Portion Size, and every issue found, fixed and verified. Here’s the whole process, with the numbers.', 'sunny', 'var(--grain)', 'var(--sky)')
      + doc(built) + '</main>\n' + FOOT)
