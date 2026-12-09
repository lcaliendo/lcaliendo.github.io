# Generates index.html (by topic), research-chronological.html, and papers/<slug>.html
# from _src/papers.json. Abstracts are lifted verbatim from the existing per-paper
# pages, never retyped. This file is deliberately pure ASCII: PowerShell 5.1 reads
# a BOM-less script as ANSI, and non-ASCII literals would break the parser.
$ErrorActionPreference = 'Stop'
$repo = Split-Path -Parent $PSScriptRoot
$data = Get-Content (Join-Path $PSScriptRoot 'papers.json') -Raw -Encoding UTF8 | ConvertFrom-Json
$S3   = $data.s3
$i = 0
foreach ($p in $data.papers) { Add-Member -InputObject $p -NotePropertyName ord -NotePropertyValue $i -Force; $i++ }
$papersDir = Join-Path $repo 'papers'
if (-not (Test-Path $papersDir)) { New-Item -ItemType Directory -Path $papersDir | Out-Null }

# Where the site will live, for absolute URLs that crawlers need.
$siteBase = 'https://lcaliendo.github.io/'
# '' when writing root pages, '../' when writing pages inside papers/.
$linkPrefix = ''

function Expand-Url([string]$u) {
  if (-not $u) { return $u }
  if ($u.StartsWith('S3/'))    { return $S3 + $u.Substring(3) }
  if ($u.StartsWith('LOCAL/')) { return $script:linkPrefix + 'files/' + $u.Substring(6) }
  return $u
}
function Get-AbsUrl([string]$u) {
  if (-not $u) { return $u }
  if ($u.StartsWith('LOCAL/')) { return $siteBase + 'files/' + $u.Substring(6) }
  if ($u.StartsWith('S3/'))    { return $S3 + $u.Substring(3) }
  return $u
}
function Get-Plain([string]$h) { return ($h -replace '<[^>]+>', '') }
function Get-Esc([string]$s) { return ($s -replace '&','&amp;' -replace '<','&lt;' -replace '>','&gt;' -replace '"','&quot;') }

function Get-Abstract($p) {
  if ($p.abstract) { return '<p>' + $p.abstract + '</p>' }
  if (-not $p.absFrom) { return $null }
  $path = Join-Path $repo ($p.absFrom -replace '/', '\')
  if (-not (Test-Path $path)) { Write-Warning "no abstract source: $($p.absFrom)"; return $null }
  $html = Get-Content $path -Raw -Encoding UTF8
  $m = [regex]::Match($html, '>\s*(?:Abstract|Introduction)\s*</h2>\s*</header>(.*?)<ul\s+class="actions"', 'Singleline')
  if (-not $m.Success) { Write-Warning "abstract not parsed: $($p.absFrom)"; return $null }
  $a = $m.Groups[1].Value.Trim()
  $a = [regex]::Replace($a, '\s+', ' ')
  return ($a -replace '>\s+<', '><')
}

$docHead = @'
<!DOCTYPE html>
<html lang="en">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
'@
$fontLink = '<link rel="stylesheet" href="https://fonts.googleapis.com/css2?family=Source+Serif+4:ital,opsz,wght@0,8..60,400;0,8..60,600;0,8..60,700;1,8..60,400&family=IBM+Plex+Mono:wght@400;500&display=swap">'

$masthead = @'
<header class="top"><div class="wrap">
<h1>Lorenzo Caliendo</h1>
<p class="role">Won Park Hahn Professor of Global Affairs and Management, and Professor of Economics, Yale University</p>
<p class="affil">
<a href="https://som.yale.edu/faculty-research/faculty-directory/lorenzo-caliendo">Yale School of Management</a> &middot;
<a href="https://jackson.yale.edu/directory/lorenzo-caliendo">Jackson School of Global Affairs</a> &middot;
<a href="https://economics.yale.edu/people/lorenzo-caliendo">Department of Economics</a> &middot;
<a href="https://cowles.yale.edu/international-trade">Cowles Foundation</a> &middot;
<a href="https://www.nber.org/people/lorenzo_caliendo">NBER</a>
</p>
<p class="addr">Yale School of Management, Office 2504<br>165 Whitney Avenue, New Haven, CT 06511-3729<br>lorenzo.caliendo@yale.edu &middot; +1 203 432 4069</p>
<p class="links"><a href="https://www.dropbox.com/scl/fi/nr0jp83o5yivq0fkw32i7/CVLC-2026.pdf?rlkey=0ys9rcrb6wkuogtsq9upqr4bx&amp;dl=0">Curriculum vitae</a></p>
</div></header>
'@

# Kept but not currently shown on the page.
$policySection = @'
<section><div class="wrap"><h2>Use by policy institutions</h2><ul class="mat">
<li><a href="https://www.imf.org/-/media/files/publications/weo/2025/april/english/ch1.pdf">World Economic Outlook, April 2025</a> &middot; International Monetary Fund. Box 1.2 builds its tariff scenarios on three models: the IMF's GIMF model and two trade models based on Caliendo and Parro (2015) and on Caliendo, Feenstra, Romalis and Taylor (2023).</li>
<li><a href="https://www.usitc.gov/publications/332/imports_plastic_and_rubber_products_china.htm">Imports of Plastic and Rubber Products from China: An Application of the Caliendo Dvorkin Parro Model</a> &middot; United States International Trade Commission, Office of Economics Working Paper 2022-05-D, David Riker, May 2022.</li>
<li><a href="https://www.bankofcanada.ca/2018/11/staff-working-paper-2018-57/">The Trade War in Numbers</a> &middot; Bank of Canada Staff Working Paper 2018-57, Karyne B. Charbonneau and Anthony Landry, November 2018. Applies the Ricardian model of Caliendo and Parro (2015) to quantify the long-run effects of the 2018 tariffs.</li>
<li><a href="https://cepr.org/voxeu/columns/recent-trade-policy-actions-insights-multiple-models">Recent trade policy actions: insights from multiple models</a> &middot; VoxEU. Compares tariff estimates across frameworks, among them models built on Caliendo and Parro (2015).</li>
</ul></div></section>
'@

$pressSection = @'
<section><div class="wrap"><h2>Commentary and Panels</h2><ul class="mat">
<li><a href="https://www.economist.com/finance-and-economics/2026/10/22/new-research-tries-to-defuse-the-china-shock">New research tries to defuse the &ldquo;China shock&rdquo;</a> &middot; The Economist, 22 October 2026. On the aggregate effect of the China shock, discussing Caliendo, Dvorkin and Parro (2019)</li>
<li><a href="https://economics.yale.edu/news/251002/new-research-shows-tariffs-lead-smaller-deficits-higher-prices-and-lower-real-consumption-us">New research shows that tariffs lead to smaller deficits, higher prices and lower real consumption in the US</a> &middot; Yale Department of Economics, 2 October 2025</li>
<li><a href="https://cepr.org/voxeu/columns/voluntary-emission-restraints-developing-economies-limited-role-trade-policy">Voluntary emission restraints in developing economies: the limited role of trade policy</a> &middot; VoxEU, 30 July 2024. With Marcelo Dolabella, Mauricio Mesquita Moreira, Matthew Murillo and Fernando Parro</li>
<li><a href="https://www.nber.org/research/videos/2022-international-trade-investment-panel-sanctions-and-global-economy">Sanctions and the Global Economy</a> &middot; Panel, NBER Summer Institute, International Trade and Investment Program, 13 July 2022. With Ruediger Bachmann, David Baqaee, Oleg Itskhoki and Guido Lorenzoni; moderated by Stephen J. Redding. <a href="https://www.youtube.com/watch?v=x7PN_OXa1Ew">Video</a>.</li>
<li><a href="https://spinup-000d1a-wp-offload-media.s3.amazonaws.com/faculty/wp-content/uploads/sites/40/2020/03/Articulo-EyM-03202020.pdf">Econom&iacute;a y Mercado</a> &middot; Diario El Pa&iacute;s, Uruguay, March 2020</li>
<li><a href="https://cepr.org/voxeu/columns/economic-effects-goods-and-factor-market-integration">The economic effects of goods and factor market integration</a> &middot; VoxEU, October 2017</li>
<li><a href="https://cepr.org/voxeu/columns/theory-and-evidence-last-two-decades-tariff-reductions">Theory and evidence for the last two decades of tariff reductions</a> &middot; VoxEU, April 2017</li>
<li><a href="https://cepr.org/voxeu/columns/organisation-production-and-firm-level-productivity">The organisation of production and firm-level productivity</a> &middot; VoxEU, January 2016</li>
<li><a href="https://blogs.lse.ac.uk/usappblog/2015/01/20/nafta-led-to-mexico-increasing-its-trade-in-intermediate-goods-resulting-in-welfare-and-trade-growth/">NAFTA led to Mexico increasing its trade in intermediate goods</a> &middot; USAPP, LSE, 20 January 2015</li>
<li><a href="https://cepr.org/voxeu/columns/firms-reorganise-grow-hiring-workers-know-and-earn-less">Firms reorganise to grow (by hiring workers that know and earn less)</a> &middot; VoxEU, August 2012</li>
</ul></div></section>
'@

# A short biography for the front page. The questions are the point: each one links
# to the paper that answers it, and carries where that paper appeared.
$aboutSection = @'
<section id="about"><div class="wrap"><h2>About</h2>
<p class="intro">Lorenzo Caliendo works on international trade and migration policy: what a policy change does to an economy as a whole, and who gains and loses while it adjusts. The research builds quantitative general equilibrium models, disciplined by data on trade, production and employment, that can evaluate a policy before it is adopted and follow the adjustment afterwards.</p>
<p class="intro">Questions the research answers:</p>
<ul class="mat">
<li><a href="papers/estimates-trade-welfare-effects-nafta.html">Who gained and who lost from NAFTA, and by how much?</a> &middot; <em>The Review of Economic Studies</em>, 2015</li>
<li><a href="papers/tariffs-and-trade-deficits.html">Do higher tariffs shrink a trade deficit, and what do they do to prices and real consumption at home?</a> &middot; Revise and resubmit, <em>American Economic Review</em></li>
<li><a href="papers/trade-and-labor-market-dynamics.html">After the surge of imports from China, how did workers move between industries and regions, and how long did the adjustment take?</a> &middot; <em>Econometrica</em>, 2019</li>
<li><a href="papers/goods-and-factor-market-integration.html">What happens to a host economy when workers are free to move across borders?</a> &middot; <em>Journal of Political Economy</em>, 2021</li>
<li><a href="papers/voluntary-emission-restraints.html">Can trade policy help a developing country meet its emissions targets?</a> &middot; NBER Working Paper 32459, 2024</li>
<li><a href="papers/impact-of-trade-on-organization-and-productivity.html">Does foreign competition change how firms organize themselves, and what they pay?</a> &middot; <em>The Quarterly Journal of Economics</em>, 2012</li>
</ul>
<p class="intro">The framework developed with Fernando Parro for the first of these is used outside the academy to evaluate tariffs: the IMF&rsquo;s World Economic Outlook, the United States International Trade Commission and the Bank of Canada have each built tariff assessments on it.</p>
<p class="intro">He is a Research Associate at the National Bureau of Economic Research, a member of the research staff at the Cowles Foundation for Research in Economics, and affiliated faculty at the Jackson School of Global Affairs, where he served as its inaugural Deputy Dean. He is an Associate Editor at <em>Econometrica</em>, the <em>Journal of the European Economic Association</em> and the <em>Journal of International Economics</em>.</p>
</div></section>
'@

$footer = '<footer><div class="wrap">PhD, University of Chicago, 2010<br>Last updated December 2026</div></footer>'

# Published and forthcoming work sorts above working papers within each theme.
function Get-Rank($p) {
  $s = Get-Plain $p.status
  if ($s -match '^(Revise and resubmit|Forthcoming)') { return 0 }
  if ($s -match '^Working paper') { return 2 }
  return 1
}

function Render-Li($p) {
  $pdf = Expand-Url $p.pdf
  $pdfLabel = if ($p.pdfLabel) { [string]$p.pdfLabel } else { 'Paper' }
  $m = $p.status
  if ($p.with) { $m += ". With $($p.with)." }
  $bits = New-Object System.Collections.ArrayList
  if ($p.versions -and $p.versions.Count -gt 0) { [void]$bits.Add("First circulated <b>$($p.versions[0].date)</b>") }
  if ($pdf) { [void]$bits.Add("<a href=`"$pdf`">$pdfLabel</a>") }
  [void]$bits.Add("<a href=`"papers/$($p.slug).html`">Abstract, versions and materials</a>")
  $sepHtml = '<span class="sep">&middot;</span>'
  $out  = "<li>`n"
  $out += "<p class=`"t`"><a href=`"papers/$($p.slug).html`">$($p.title)</a></p>`n"
  $out += "<p class=`"m`">$m</p>`n"
  $out += "<p class=`"w`">$($bits -join $sepHtml)</p>`n"
  $out += "</li>"
  return $out
}

# Publication category: peer-reviewed article, handbook/comment/chapter, or working paper.
function Get-Category($p) {
  if ($p.cat) { return [string]$p.cat }
  $s = Get-Plain $p.status
  if ($s -match '^(Working paper|Revise and resubmit)') { return 'working' }
  if ($s -match '^In ')          { return 'handbook' }
  if ($s -match 'Handbook of')   { return 'handbook' }
  if ((Get-Plain $p.title) -match '^A Comment on') { return 'handbook' }
  return 'peer'
}

# Which topic a paper sits under in the category view. A paper appears once there,
# so catTheme overrides theme where the primary topic differs from the shelf it belongs on.
function Get-CatTheme($p) {
  if ($p.catTheme) { return $p.catTheme }
  return $p.theme
}

# Front-page grouping: the peer-reviewed list runs in two groups, so everything
# that is not an organizations paper sits in the main group.
function Get-CatGroup($p) {
  if ((Get-CatTheme $p) -eq 'firms') { return 'firms' }
  return 'main'
}

# Sort key for when a paper first circulated: YYYYMMDD taken from the earliest
# version's date. A bare year sorts as 1 January; a paper with no version history
# falls back to its publication year.
$monthNames = @('January','February','March','April','May','June','July','August','September','October','November','December')
function Get-CircKey($p) {
  $d = ''
  if ($p.versions -and $p.versions.Count -gt 0) { $d = [string]$p.versions[0].date }
  if (-not $d) { return ([int]$p.year * 10000) }
  if ($d -match '(\d{4})') { $y = [int]$matches[1] } else { return ([int]$p.year * 10000) }
  $mo = 0
  for ($i = 0; $i -lt 12; $i++) { if ($d -match $monthNames[$i]) { $mo = $i + 1; break } }
  $day = 0
  if ($d -match '^(\d{1,2})\s') { $day = [int]$matches[1] }
  return ($y * 10000 + $mo * 100 + $day)
}

function Get-Toggle([string]$current) {
  $a = if ($current -eq 'cat')    { '<span class="cur">Listed by category</span>' }      else { '<a href="index.html">Listed by category</a>' }
  $b = if ($current -eq 'topic')  { '<span class="cur">Listed by topic</span>' }         else { '<a href="research-topics.html">Listed by topic</a>' }
  $c = if ($current -eq 'chrono') { '<span class="cur">Listed chronologically</span>' }  else { '<a href="research-chronological.html">Listed chronologically</a>' }
  return "<p class=`"viewtoggle`">$a$b$c</p>"
}

# Category view: peer-reviewed first in two groups; then handbooks, reviews and comments; then working papers.
$catOrder       = @(@{id='peer';name='Peer-reviewed articles'},@{id='handbook';name='Handbooks, reviews and comments'},@{id='working';name='Working papers'})
$peerGroupOrder = @('main','firms')

# ============================= paper pages ===================================
$built = 0
$linkPrefix = '../'
foreach ($p in $data.papers) {
  $sb = New-Object System.Text.StringBuilder
  $pdf = Expand-Url $p.pdf
  $pdfAbs = Get-AbsUrl $p.pdf
  $pdfLab = if ($p.pdfLabel) { [string]$p.pdfLabel } else { 'Paper' }
  $titlePlain = Get-Plain $p.title

  [void]$sb.AppendLine($docHead)
  [void]$sb.AppendLine("<title>$(Get-Esc $titlePlain) &mdash; Lorenzo Caliendo</title>")
  [void]$sb.AppendLine("<meta name=`"description`" content=`"$(Get-Esc $titlePlain). $(Get-Esc (Get-Plain $p.status))`">")
  [void]$sb.AppendLine("<meta name=`"citation_title`" content=`"$(Get-Esc $titlePlain)`">")
  foreach ($a in $p.authors) { [void]$sb.AppendLine("<meta name=`"citation_author`" content=`"$(Get-Esc $a)`">") }
  if ($p.date)    { [void]$sb.AppendLine("<meta name=`"citation_publication_date`" content=`"$($p.date)`">") }
  if ($p.journal) { [void]$sb.AppendLine("<meta name=`"citation_journal_title`" content=`"$(Get-Esc $p.journal)`">") }
  if ($p.volume)  { [void]$sb.AppendLine("<meta name=`"citation_volume`" content=`"$($p.volume)`">") }
  if ($p.issue)   { [void]$sb.AppendLine("<meta name=`"citation_issue`" content=`"$($p.issue)`">") }
  if ($p.pages)   {
    $pp = $p.pages -split '-'
    [void]$sb.AppendLine("<meta name=`"citation_firstpage`" content=`"$($pp[0])`">")
    if ($pp.Count -gt 1) { [void]$sb.AppendLine("<meta name=`"citation_lastpage`" content=`"$($pp[1])`">") }
  }
  if ($p.doi)     { [void]$sb.AppendLine("<meta name=`"citation_doi`" content=`"$(Get-Esc $p.doi)`">") }
  if ($pdfAbs -and $pdfAbs.EndsWith('.pdf')) { [void]$sb.AppendLine("<meta name=`"citation_pdf_url`" content=`"$(Get-Esc $pdfAbs)`">") }
  [void]$sb.AppendLine($fontLink)
  [void]$sb.AppendLine('<link rel="stylesheet" href="../style.css">')
  [void]$sb.AppendLine('</head>')
  [void]$sb.AppendLine('<body>')

  [void]$sb.AppendLine('<header class="paper"><div class="wrap">')
  [void]$sb.AppendLine('<a class="back" href="../index.html">&larr; Lorenzo Caliendo</a>')
  [void]$sb.AppendLine("<h1>$($p.title)</h1>")
  if ($p.with) { [void]$sb.AppendLine("<p class=`"byline`">with $($p.with)</p>") }
  [void]$sb.AppendLine("<p class=`"publine`">$($p.status)</p>")

  $btns = New-Object System.Collections.ArrayList
  if ($pdf) { [void]$btns.Add("<a href=`"$pdf`">$pdfLab</a>") }
  if ($p.versions -and $p.versions.Count -gt 0) { [void]$btns.Add('<a href="#versions">Versions</a>') }
  if ($p.bib) { [void]$btns.Add("<a href=`"../$($p.bib)`" download>Citation</a>") }
  foreach ($e in $p.extras) { [void]$btns.Add("<a href=`"$(Expand-Url $e.url)`">$($e.label)</a>") }
  if ($btns.Count) { [void]$sb.AppendLine("<p class=`"getit`">$($btns -join '')</p>") }
  [void]$sb.AppendLine('</div></header>')
  [void]$sb.AppendLine('<main>')

  $abs = Get-Abstract $p
  if ($abs) {
    $lbl = if ($p.absLabel) { $p.absLabel } else { 'Abstract' }
    [void]$sb.AppendLine("<section><div class=`"wrap`"><h2>$lbl</h2><div class=`"abstract`">$abs</div></div></section>")
  }

  if ($p.versions -and $p.versions.Count -gt 0) {
    [void]$sb.AppendLine('<section id="versions"><div class="wrap"><h2>Versions</h2><ol class="versions">')
    foreach ($v in $p.versions) {
      $txt = $v.text
      if ($v.url) { $txt = "<a href=`"$(Expand-Url $v.url)`">$txt</a>" }
      [void]$sb.AppendLine("<li><span class=`"vd`">$($v.date)</span><span class=`"vt`">$txt</span></li>")
    }
    [void]$sb.AppendLine('</ol></div></section>')
  }

  if ($p.media -and $p.media.Count -gt 0) {
    $noted = @($p.media | Where-Object { $_.n })
    if ($noted.Count -eq $p.media.Count) {
      $ml = ($p.media | ForEach-Object { "<li><a href=`"$($_.u)`">$($_.t)</a> &middot; $($_.n)</li>" }) -join "`n"
      [void]$sb.AppendLine("<section><div class=`"wrap`"><h2>Selected coverage</h2><ul class=`"mat`">`n$ml`n</ul></div></section>")
    } else {
      $ml = ($p.media | ForEach-Object { "<a href=`"$($_.u)`">$($_.t)</a>" }) -join ' &middot; '
      [void]$sb.AppendLine("<section><div class=`"wrap`"><h2>Selected coverage</h2><p class=`"media`">$ml</p></div></section>")
    }
  }

  [void]$sb.AppendLine('</main>')
  [void]$sb.AppendLine('<footer><div class="wrap">Lorenzo Caliendo &middot; Yale University &middot; lorenzo.caliendo@yale.edu</div></footer>')

  $ldAuthors = ($p.authors | ForEach-Object { '"' + $_ + '"' }) -join ','
  $ld = '{"@context":"https://schema.org","@type":"ScholarlyArticle","name":"' + (Get-Esc $titlePlain) + '","author":[' + $ldAuthors + ']'
  if ($p.date)    { $ld += ',"datePublished":"' + ($p.date -replace '/','-') + '"' }
  if ($p.journal) { $ld += ',"isPartOf":{"@type":"Periodical","name":"' + $p.journal + '"}' }
  if ($p.pages)   { $ld += ',"pagination":"' + $p.pages + '"' }
  if ($p.doi)     { $ld += ',"identifier":{"@type":"PropertyValue","propertyID":"DOI","value":"' + $p.doi + '"},"sameAs":"https://doi.org/' + $p.doi + '"' }
  if ($pdfAbs)    { $ld += ',"url":"' + $pdfAbs + '"' }
  $ld += '}'
  [void]$sb.AppendLine("<script type=`"application/ld+json`">$ld</script>")
  [void]$sb.AppendLine('</body></html>')

  Set-Content -Path (Join-Path $papersDir "$($p.slug).html") -Value $sb.ToString() -Encoding UTF8
  $built++
}

# ===================== index.html (by category, default) =====================
$linkPrefix = ''
$ix = New-Object System.Text.StringBuilder
[void]$ix.AppendLine($docHead)
[void]$ix.AppendLine('<title>Lorenzo Caliendo</title>')
[void]$ix.AppendLine('<meta name="description" content="Lorenzo Caliendo, Won Park Hahn Professor of Global Affairs and Management and Professor of Economics at Yale University. Research on international trade, economic geography and the quantitative evaluation of trade policy.">')
[void]$ix.AppendLine($fontLink)
[void]$ix.AppendLine('<link rel="stylesheet" href="style.css">')
[void]$ix.AppendLine('</head><body>')
[void]$ix.AppendLine($masthead)
[void]$ix.AppendLine('<main>')
[void]$ix.AppendLine($aboutSection)
[void]$ix.AppendLine('<section><div class="wrap"><h2>Research</h2>')
[void]$ix.AppendLine((Get-Toggle 'cat'))
[void]$ix.AppendLine('<p class="intro">Each paper has its own page giving the abstract, the replication materials, and the full sequence of versions with dates.</p>')
$catJumps = ($catOrder | ForEach-Object { "<a href=`"#$($_.id)`">$($_.name)</a>" }) -join ' &middot; '
[void]$ix.AppendLine("<p class=`"topics`">$catJumps</p>")
[void]$ix.AppendLine('</div></section>')

foreach ($cat in $catOrder) {
  $inCat = @($data.papers | Where-Object { (Get-Category $_) -eq $cat.id })
  if (-not $inCat.Count) { continue }
  [void]$ix.AppendLine("<section id=`"$($cat.id)`"><div class=`"wrap`"><h2>$($cat.name)</h2>")
  if ($cat.id -eq 'peer') {
    # two groups, each listed in the order the work first circulated, oldest first
    foreach ($gid in $peerGroupOrder) {
      $grp = $data.catThemes | Where-Object { $_.id -eq $gid }
      $items = @($inCat | Where-Object { (Get-CatGroup $_) -eq $gid } |
                 Sort-Object -Property @{Expression={Get-CircKey $_};Descending=$false}, @{Expression='year';Descending=$false}, @{Expression='ord';Descending=$false})
      if (-not $items.Count) { continue }
      [void]$ix.AppendLine("<h3 class=`"sub`">$($grp.name)</h3>")
      [void]$ix.AppendLine('<ol class="bib">')
      foreach ($p in $items) { [void]$ix.AppendLine((Render-Li $p)) }
      [void]$ix.AppendLine('</ol>')
    }
  } else {
    $items = @($inCat | Sort-Object -Property @{Expression={Get-Rank $_};Descending=$false}, @{Expression='year';Descending=$true}, @{Expression='ord';Descending=$false})
    [void]$ix.AppendLine('<ol class="bib">')
    foreach ($p in $items) { [void]$ix.AppendLine((Render-Li $p)) }
    [void]$ix.AppendLine('</ol>')
  }
  [void]$ix.AppendLine('</div></section>')
}

[void]$ix.AppendLine($pressSection)
[void]$ix.AppendLine('</main>')
[void]$ix.AppendLine($footer)
[void]$ix.AppendLine(@"
<script type="application/ld+json">
{"@context":"https://schema.org","@type":"ProfilePage","dateModified":"$(Get-Date -Format 'yyyy-MM-dd')",
"mainEntity":{"@type":"Person","name":"Lorenzo Caliendo",
"jobTitle":"Won Park Hahn Professor of Global Affairs and Management, and Professor of Economics",
"description":"Economist working on international trade and migration policy: the aggregate, sectoral and regional effects of trade agreements and tariffs, how labour markets adjust to trade shocks, and how foreign competition shapes the organization of firms.",
"email":"lorenzo.caliendo@yale.edu","url":"https://lcaliendo.github.io/",
"affiliation":[{"@type":"CollegeOrUniversity","name":"Yale University"},{"@type":"Organization","name":"National Bureau of Economic Research"},{"@type":"Organization","name":"Cowles Foundation for Research in Economics"}],
"alumniOf":{"@type":"CollegeOrUniversity","name":"University of Chicago"},
"knowsAbout":["International trade","Trade policy","Quantitative trade models","Economic geography","Labor market dynamics","Migration"],
"sameAs":["https://www.nber.org/people/lorenzo_caliendo","https://cowles.yale.edu/people/lorenzo-caliendo"]}}
</script>
"@)
[void]$ix.AppendLine('</body></html>')
Set-Content -Path (Join-Path $repo 'index.html') -Value $ix.ToString() -Encoding UTF8

# ======================== research-topics.html (by topic) ====================
$tp = New-Object System.Text.StringBuilder
[void]$tp.AppendLine($docHead)
[void]$tp.AppendLine('<title>Research, listed by topic &mdash; Lorenzo Caliendo</title>')
[void]$tp.AppendLine('<meta name="description" content="Research of Lorenzo Caliendo, grouped by topic, with papers listed under every topic they belong to.">')
[void]$tp.AppendLine($fontLink)
[void]$tp.AppendLine('<link rel="stylesheet" href="style.css">')
[void]$tp.AppendLine('</head><body>')
[void]$tp.AppendLine($masthead)
[void]$tp.AppendLine('<main>')
[void]$tp.AppendLine('<section><div class="wrap"><h2>Research</h2>')
[void]$tp.AppendLine((Get-Toggle 'topic'))
[void]$tp.AppendLine('<p class="intro">Grouped by topic. Papers that speak to more than one topic are listed under each.</p>')
$jumps = ($data.themes | ForEach-Object { "<a href=`"#$($_.id)`">$($_.name)</a>" }) -join ' &middot; '
[void]$tp.AppendLine("<p class=`"topics`">$jumps</p>")
[void]$tp.AppendLine('</div></section>')
foreach ($theme in $data.themes) {
  $items = @($data.papers |
             Where-Object { $_.theme -eq $theme.id -or ($_.also -and ($_.also -contains $theme.id)) } |
             Sort-Object -Property @{Expression={Get-Rank $_};Descending=$false}, @{Expression='year';Descending=$true}, @{Expression='ord';Descending=$false})
  if (-not $items.Count) { continue }
  [void]$tp.AppendLine("<section id=`"$($theme.id)`"><div class=`"wrap`"><h2>$($theme.name)</h2><ol class=`"bib`">")
  foreach ($p in $items) { [void]$tp.AppendLine((Render-Li $p)) }
  [void]$tp.AppendLine('</ol></div></section>')
}
[void]$tp.AppendLine('</main>')
[void]$tp.AppendLine($footer)
[void]$tp.AppendLine('</body></html>')
Set-Content -Path (Join-Path $repo 'research-topics.html') -Value $tp.ToString() -Encoding UTF8

# ==================== research-chronological.html ============================
$ch = New-Object System.Text.StringBuilder
[void]$ch.AppendLine($docHead)
[void]$ch.AppendLine('<title>Research, listed chronologically &mdash; Lorenzo Caliendo</title>')
[void]$ch.AppendLine('<meta name="description" content="Research of Lorenzo Caliendo, listed chronologically, with the date each paper first circulated.">')
[void]$ch.AppendLine($fontLink)
[void]$ch.AppendLine('<link rel="stylesheet" href="style.css">')
[void]$ch.AppendLine('</head><body>')
[void]$ch.AppendLine($masthead)
[void]$ch.AppendLine('<main>')
[void]$ch.AppendLine('<section><div class="wrap"><h2>Research</h2>')
[void]$ch.AppendLine((Get-Toggle 'chrono'))
[void]$ch.AppendLine('<p class="intro">Ordered by the date each paper first circulated, most recent first. Each paper has its own page giving the abstract, the replication materials, and the full sequence of versions with dates.</p>')
[void]$ch.AppendLine('</div></section>')
$all = @($data.papers | Sort-Object -Property @{Expression={Get-CircKey $_};Descending=$true}, @{Expression='year';Descending=$true}, @{Expression='ord';Descending=$false})
[void]$ch.AppendLine('<section><div class="wrap"><ol class="bib">')
foreach ($p in $all) { [void]$ch.AppendLine((Render-Li $p)) }
[void]$ch.AppendLine('</ol></div></section>')
[void]$ch.AppendLine('</main>')
[void]$ch.AppendLine($footer)
[void]$ch.AppendLine('</body></html>')
Set-Content -Path (Join-Path $repo 'research-chronological.html') -Value $ch.ToString() -Encoding UTF8

"paper pages built : $built"
"index.html        : $([math]::Round((Get-Item (Join-Path $repo 'index.html')).Length/1KB,1)) KB"
"chronological     : $([math]::Round((Get-Item (Join-Path $repo 'research-chronological.html')).Length/1KB,1)) KB"
"topics            : $([math]::Round((Get-Item (Join-Path $repo 'research-topics.html')).Length/1KB,1)) KB"
