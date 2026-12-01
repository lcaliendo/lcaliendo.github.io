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
<a href="https://som.yale.edu/faculty/lorenzo-caliendo">Yale School of Management</a> &middot;
<a href="https://jackson.yale.edu/person/lorenzo-caliendo/">Jackson School of Global Affairs</a> &middot;
<a href="https://economics.yale.edu/people/lorenzo-caliendo">Department of Economics</a> &middot;
<a href="https://cowles.yale.edu/">Cowles Foundation</a> &middot;
<a href="https://www.nber.org/people/lorenzo_caliendo">NBER</a>
</p>
<p class="addr">Yale School of Management, Office 2504<br>165 Whitney Avenue, New Haven, CT 06511-3729<br>lorenzo.caliendo@yale.edu &middot; +1 203 432 4069</p>
<p class="links"><a href="https://www.dropbox.com/scl/fi/nr0jp83o5yivq0fkw32i7/CVLC-2026.pdf?rlkey=0ys9rcrb6wkuogtsq9upqr4bx&amp;dl=0">Curriculum vitae</a></p>
</div></header>
'@

$pressSection = @'
<section><div class="wrap"><h2>Commentary and press</h2><ul class="mat">
<li><a href="https://spinup-000d1a-wp-offload-media.s3.amazonaws.com/faculty/wp-content/uploads/sites/40/2020/03/Articulo-EyM-03202020.pdf">Econom&iacute;a y Mercado</a> &middot; Diario El Pa&iacute;s, Uruguay, March 2020</li>
<li><a href="https://cepr.org/voxeu/columns/economic-effects-goods-and-factor-market-integration">The economic effects of goods and factor market integration</a> &middot; VoxEU, October 2017</li>
<li><a href="https://voxeu.org/article/theory-and-evidence-last-two-decades-tariff-reductions">Theory and evidence for the last two decades of tariff reductions</a> &middot; VoxEU, April 2017</li>
<li><a href="https://cepr.org/voxeu/columns/organisation-production-and-firm-level-productivity">The organisation of production and firm-level productivity</a> &middot; VoxEU, January 2016</li>
<li><a href="https://blogs.lse.ac.uk/usappblog/2015/01/20/nafta-led-to-mexico-increasing-its-trade-in-intermediate-goods-resulting-in-welfare-and-trade-growth/">NAFTA led to Mexico increasing its trade in intermediate goods</a> &middot; USAPP, LSE, December 2014</li>
<li><a href="https://cepr.org/voxeu/columns/firms-reorganise-grow-hiring-workers-know-and-earn-less">Firms reorganise to grow, by hiring workers that know and earn less</a> &middot; VoxEU, August 2012</li>
</ul></div></section>
'@

$overviewSection = @'
<section><div class="wrap"><h2>Overview of the research program</h2>
<div class="overview">
<p class="t"><a href="https://www.nber.org/reporter/2025number4/quantitative-trade-policy-changing-world">Quantitative Trade Policy in a Changing World</a></p>
<p class="m"><em>NBER Reporter</em> 2025:4. With Fernando Parro.</p>
<p class="ovnote">A summary of the research described below.</p>
</div>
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
  $m = $p.status
  if ($p.with) { $m += ". With $($p.with)." }
  $bits = New-Object System.Collections.ArrayList
  if ($p.versions -and $p.versions.Count -gt 0) { [void]$bits.Add("First circulated <b>$($p.versions[0].date)</b>") }
  if ($pdf) { [void]$bits.Add("<a href=`"$pdf`">Paper</a>") }
  [void]$bits.Add("<a href=`"papers/$($p.slug).html`">Abstract, versions and materials</a>")
  $sepHtml = '<span class="sep">&middot;</span>'
  $out  = "<li>`n"
  $out += "<p class=`"t`"><a href=`"papers/$($p.slug).html`">$($p.title)</a></p>`n"
  $out += "<p class=`"m`">$m</p>`n"
  $out += "<p class=`"w`">$($bits -join $sepHtml)</p>`n"
  $out += "</li>"
  return $out
}

function Get-Toggle([string]$current) {
  $a = if ($current -eq 'topic') { '<span class="cur">Listed by topic</span>' } else { '<a href="index.html">Listed by topic</a>' }
  $b = if ($current -eq 'chrono') { '<span class="cur">Listed chronologically</span>' } else { '<a href="research-chronological.html">Listed chronologically</a>' }
  return "<p class=`"viewtoggle`">$a$b</p>"
}

# ============================= paper pages ===================================
$built = 0
$linkPrefix = '../'
foreach ($p in $data.papers) {
  $sb = New-Object System.Text.StringBuilder
  $pdf = Expand-Url $p.pdf
  $pdfAbs = Get-AbsUrl $p.pdf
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
  if ($pdf) { [void]$btns.Add("<a href=`"$pdf`">Paper</a>") }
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
    [void]$sb.AppendLine('<section><div class="wrap"><h2>Versions</h2><ol class="versions">')
    foreach ($v in $p.versions) {
      $txt = $v.text
      if ($v.url) { $txt = "<a href=`"$(Expand-Url $v.url)`">$txt</a>" }
      [void]$sb.AppendLine("<li><span class=`"vd`">$($v.date)</span><span class=`"vt`">$txt</span></li>")
    }
    [void]$sb.AppendLine('</ol></div></section>')
  }

  if ($p.media -and $p.media.Count -gt 0) {
    $ml = ($p.media | ForEach-Object { "<a href=`"$($_.u)`">$($_.t)</a>" }) -join ' &middot; '
    [void]$sb.AppendLine("<section><div class=`"wrap`"><h2>Selected coverage</h2><p class=`"media`">$ml</p></div></section>")
  }

  [void]$sb.AppendLine('</main>')
  [void]$sb.AppendLine('<footer><div class="wrap">Lorenzo Caliendo &middot; Yale University &middot; lorenzo.caliendo@yale.edu</div></footer>')

  $ldAuthors = ($p.authors | ForEach-Object { '"' + $_ + '"' }) -join ','
  $ld = '{"@context":"https://schema.org","@type":"ScholarlyArticle","name":"' + (Get-Esc $titlePlain) + '","author":[' + $ldAuthors + ']'
  if ($p.date)    { $ld += ',"datePublished":"' + ($p.date -replace '/','-') + '"' }
  if ($p.journal) { $ld += ',"isPartOf":{"@type":"Periodical","name":"' + $p.journal + '"}' }
  if ($p.pages)   { $ld += ',"pagination":"' + $p.pages + '"' }
  if ($pdfAbs)    { $ld += ',"url":"' + $pdfAbs + '"' }
  $ld += '}'
  [void]$sb.AppendLine("<script type=`"application/ld+json`">$ld</script>")
  [void]$sb.AppendLine('</body></html>')

  Set-Content -Path (Join-Path $papersDir "$($p.slug).html") -Value $sb.ToString() -Encoding UTF8
  $built++
}

# ========================= index.html (by topic) =============================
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
[void]$ix.AppendLine('<section><div class="wrap"><h2>Research</h2>')
[void]$ix.AppendLine((Get-Toggle 'topic'))
[void]$ix.AppendLine('<p class="intro">International trade, economic geography, and the quantitative evaluation of trade policy. My work develops methods for computing counterfactuals in general equilibrium models whose fundamentals are not observed, and applies them to trade agreements, tariffs, regional and sectoral shocks, labor market adjustment, migration, and trade imbalances.</p>')
[void]$ix.AppendLine('<p class="intro">Each paper has its own page giving the abstract, the replication materials, and the full sequence of versions with dates.</p>')
$jumps = ($data.themes | ForEach-Object { "<a href=`"#$($_.id)`">$($_.name)</a>" }) -join ' &middot; '
[void]$ix.AppendLine("<p class=`"topics`">$jumps</p>")
[void]$ix.AppendLine('</div></section>')
[void]$ix.AppendLine($overviewSection)

foreach ($theme in $data.themes) {
  $items = @($data.papers |
             Where-Object { $_.theme -eq $theme.id -or ($_.also -and ($_.also -contains $theme.id)) } |
             Sort-Object -Property @{Expression={Get-Rank $_};Descending=$false}, @{Expression='year';Descending=$true}, @{Expression='ord';Descending=$false})
  if (-not $items.Count) { continue }
  [void]$ix.AppendLine("<section id=`"$($theme.id)`"><div class=`"wrap`"><h2>$($theme.name)</h2><ol class=`"bib`">")
  foreach ($p in $items) { [void]$ix.AppendLine((Render-Li $p)) }
  [void]$ix.AppendLine('</ol></div></section>')
}
[void]$ix.AppendLine($pressSection)
[void]$ix.AppendLine('</main>')
[void]$ix.AppendLine($footer)
[void]$ix.AppendLine(@'
<script type="application/ld+json">
{"@context":"https://schema.org","@type":"ProfilePage","dateModified":"2026-12-01",
"mainEntity":{"@type":"Person","name":"Lorenzo Caliendo",
"jobTitle":"Won Park Hahn Professor of Global Affairs and Management, and Professor of Economics",
"email":"lorenzo.caliendo@yale.edu","url":"https://lcaliendo.github.io/",
"affiliation":[{"@type":"CollegeOrUniversity","name":"Yale University"},{"@type":"Organization","name":"National Bureau of Economic Research"},{"@type":"Organization","name":"Cowles Foundation for Research in Economics"}],
"alumniOf":{"@type":"CollegeOrUniversity","name":"University of Chicago"},
"knowsAbout":["International trade","Trade policy","Quantitative trade models","Economic geography","Labor market dynamics","Migration"],
"sameAs":["https://www.nber.org/people/lorenzo_caliendo","https://cowles.yale.edu/people/lorenzo-caliendo"]}}
</script>
'@)
[void]$ix.AppendLine('</body></html>')
Set-Content -Path (Join-Path $repo 'index.html') -Value $ix.ToString() -Encoding UTF8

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
[void]$ch.AppendLine('<p class="intro">Each paper has its own page giving the abstract, the replication materials, and the full sequence of versions with dates.</p>')
[void]$ch.AppendLine('</div></section>')
$all = @($data.papers | Sort-Object -Property @{Expression='year';Descending=$true}, @{Expression='ord';Descending=$false})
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
