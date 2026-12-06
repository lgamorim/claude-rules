<#
.SYNOPSIS
    Copy a rule profile — optionally recomposed — into a target repository, or
    report drift between the two.

.DESCRIPTION
    Resolves the `@import` lines of `.claude/rules/profiles/<Profile>.md` and
    copies each referenced module into the target repo's `.claude/rules/`,
    preserving the core/archetype/overlays layout.

    A profile's workflow posture is a default, not a fixed pairing, and some
    overlays are opt-in (see profiles/README.md). -Workflow swaps the posture;
    -Add appends opt-in overlays. Either one makes the result a *composition*:
    the profile manifest no longer describes the set, so it is not copied, and
    the script prints the `@import` lines to paste into the target's CLAUDE.md.

    A sync stamps the source commit (HEAD of this checkout) into the target's
    `.claude/rules/.sync-source`, so a later audit knows what it was synced
    from, followed by the set's composition: the profile, the workflow
    posture the set ends up with, and the overlays -Add appended to it.
    Claude Code (2.1.207) loads the `.md` files under `.claude/rules/` as
    rules; this file is not one, so Claude Code does not load it as a rule.

    With -Check, nothing is written: the script reports MISSING or DRIFT for
    each file instead, so a consuming repo can be audited against the source.
    It also reports as EXTRA every `.md` file directly under the target's
    `.claude/rules/core`, `archetype`, `overlays`, or `profiles` that is not
    in the set — a module renamed or dropped since the last sync. It prints
    the source commit and the stamped one, and lists the commits between them
    that touched a file in the set or an EXTRA file.

    A sync deletes each of those files, since Claude Code loads it as a rule
    whether or not the target's CLAUDE.md imports it: the four folders belong
    to the sync, and a consumer's own rules go in `.claude/rules/project/`.
    It deletes a file only when the target's git tracks it and it has no
    staged or unstaged change, so git can give it back. A file marked
    skip-worktree or assume-unchanged, whose changes `git status` does not
    report, is never deleted, and neither is an unmerged one. It keeps every
    file it does not delete, lists it as `kept`, and exits 1 once the rest
    of the sync is done.

    Nothing else under the target's `.claude/rules/` is written, examined, or
    reported, so neither a sync nor -Check touches the rule files a consuming
    repo keeps in `.claude/rules/project/`.

    -Check needs only -Target when the stamp records the composition: the
    audit compares against the stamped set. Flags passed with it describe the
    whole set, as for a sync, and when that set differs from the stamped one
    the script reports both and stops without auditing. A stamp holding only
    the commit, written by an older sync, or no stamp at all records no
    composition, so -Check then needs -Profile and the same -Workflow/-Add
    arguments that were used to sync, or it compares against the wrong set.

.EXAMPLE
    ./tools/sync.ps1 -Target C:\Git\me\my-lib -Profile library-team

.EXAMPLE
    ./tools/sync.ps1 -Target C:\Git\me\my-app -Profile application-solo -Workflow team

.EXAMPLE
    ./tools/sync.ps1 -Target C:\Git\me\my-app -Check

.EXAMPLE
    ./tools/sync.ps1 -Target C:\Git\me\my-app -Profile application-solo -Add persistence-efcore -Check
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)] [string] $Target,
    [string] $Profile,
    [ValidateSet('solo', 'team')] [string] $Workflow,
    [string[]] $Add = @(),
    [switch] $Check
)

$ErrorActionPreference = 'Stop'

# Read a text file for comparison with line endings normalized to LF. Consuming
# repos may check out with `eol=lf` (.gitattributes) while this worktree is
# CRLF, so a byte-level compare (Get-FileHash) reports DRIFT for identical
# text. -Encoding utf8 is explicit because Windows PowerShell 5.1 misreads a
# BOM-less UTF-8 file as ANSI.
function Get-NormalizedContent([string] $Path) {
    (Get-Content $Path -Raw -Encoding utf8) -replace "`r`n", "`n"
}

$sourceRoot = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path

# Run git in this checkout and return its output lines, or nothing when it
# fails (no git checkout, unknown commit). Errors are not terminating here:
# Windows PowerShell 5.1 turns a redirected stderr line into an error record,
# which 'Stop' would throw. Callers quote '--', which PowerShell otherwise
# takes as its own end-of-parameters marker and never passes on.
function Invoke-SourceGit {
    $ErrorActionPreference = 'Continue'
    $output = & git -C $sourceRoot @args 2>$null
    if ($LASTEXITCODE -eq 0) { $output }
}

# The same for the target's git, which Invoke-SourceGit never reads. An empty
# result cannot tell a failure from no output, so callers that need to tell
# them apart check $LASTEXITCODE instead.
function Invoke-TargetGit {
    $ErrorActionPreference = 'Continue'
    & git -C $Target @args 2>$null
}

# The composition as the flags that rebuild it, e.g.
# `-Profile application-solo -Workflow team -Add persistence-efcore`.
function Format-Set([string] $ProfileName, [string] $Posture, [string[]] $Overlays) {
    $text = "-Profile $ProfileName"
    if ($Posture) { $text += " -Workflow $Posture" }
    if ($Overlays.Count -gt 0) { $text += " -Add $($Overlays -join ',')" }
    $text
}

$rulesRoot = (Resolve-Path (Join-Path $PSScriptRoot '..\.claude\rules')).Path

if (-not (Test-Path $Target)) { throw "Target repo not found: $Target" }
# Absolute from here on: .NET calls such as File.WriteAllText resolve a
# relative path against the process directory, which Set-Location never moves.
$Target = (Resolve-Path $Target).Path

# The stamp holds the source commit on its first line, then one `key: value`
# line each for the profile, the workflow posture, and the appended overlays.
# A stamp from an older sync holds the commit alone.
$stampPath = Join-Path $Target '.claude\rules\.sync-source'
$targetSha = $null
$stamp = @{}
if (Test-Path $stampPath) {
    $stampLines = @(Get-Content $stampPath -Encoding utf8)
    if ($stampLines.Count -gt 0) { $targetSha = "$($stampLines[0])".Trim() }
    foreach ($line in $stampLines | Select-Object -Skip 1) {
        if ($line -match '^(profile|workflow|add):(.*)$') { $stamp[$Matches[1]] = $Matches[2].Trim() }
    }
}
$stampedProfile = $stamp['profile']
$stampedPosture = $stamp['workflow']
$stampedAdd = @("$($stamp['add'])" -split '[,\s]+' | Where-Object { $_ })

# Without -Profile, -Check audits the set the stamp records.
$fromStamp = -not $Profile
if ($fromStamp) {
    if ($Workflow -or $Add.Count -gt 0) {
        throw '-Workflow and -Add describe a set only together with -Profile.'
    }
    if (-not $Check) { throw 'A sync needs -Profile; only -Check reads the set from the stamp.' }
    if (-not $stampedProfile) {
        $why = if (Test-Path $stampPath) { "$stampPath records no composition" } else { "$Target has no .sync-source stamp" }
        throw "$why, so -Check needs the -Profile, -Workflow, and -Add arguments the target was synced with."
    }
    $Profile = $stampedProfile
    if ($stampedPosture) { $Workflow = $stampedPosture }
    $Add = $stampedAdd
}

$profilePath = Join-Path $rulesRoot "profiles\$Profile.md"
if (-not (Test-Path $profilePath)) {
    $available = Get-ChildItem (Join-Path $rulesRoot 'profiles') -Filter '*.md' |
                 Where-Object { $_.BaseName -ne 'README' } |
                 ForEach-Object { $_.BaseName }
    throw "Unknown profile '$Profile'. Available: $($available -join ', ')"
}

# Modules the profile imports, in declaration order.
$modules = @(Select-String -Path $profilePath -Pattern '^\s*@(\S+\.md)\s*$' |
             ForEach-Object { $_.Matches[0].Groups[1].Value } |
             ForEach-Object { (Resolve-Path (Join-Path (Split-Path $profilePath) $_)).Path })

$composed = $false

# Swap the workflow posture in place, so the module keeps its position.
if ($Workflow) {
    $wantedPath = Join-Path $rulesRoot "overlays\workflow-$Workflow.md"
    if (-not (Test-Path $wantedPath)) { throw "No overlay for workflow posture '$Workflow'." }
    $wanted = (Resolve-Path $wantedPath).Path

    $current = @($modules | Where-Object {
        $_ -like '*overlays\workflow-solo.md' -or $_ -like '*overlays\workflow-team.md'
    })
    if ($current.Count -eq 0) { throw "Profile '$Profile' imports no workflow overlay to swap." }

    if ($current[0] -ne $wanted) {
        $modules = @($modules | ForEach-Object { if ($_ -eq $current[0]) { $wanted } else { $_ } })
        $composed = $true
    }
}

# Append opt-in overlays (e.g. persistence-efcore, workflow-agent-review-solo).
# Only those the set did not already hold are recorded in the stamp.
$appended = @()
foreach ($name in $Add) {
    $overlayPath = Join-Path $rulesRoot "overlays\$name.md"
    if (-not (Test-Path $overlayPath)) {
        $available = Get-ChildItem (Join-Path $rulesRoot 'overlays') -Filter '*.md' |
                     ForEach-Object { $_.BaseName }
        throw "Unknown overlay '$name'. Available: $($available -join ', ')"
    }
    $overlay = (Resolve-Path $overlayPath).Path
    if ($modules -notcontains $overlay) {
        $modules += $overlay
        $appended += $name
        $composed = $true
    }
}

# An agent-review overlay is posture-matched: pairing it with the opposite
# workflow overlay would copy a set the rules themselves forbid.
$posture = @($modules | Where-Object {
    $_ -like '*overlays\workflow-solo.md' -or $_ -like '*overlays\workflow-team.md'
})
foreach ($variant in 'solo', 'team') {
    $review = @($modules | Where-Object { $_ -like "*overlays\workflow-agent-review-$variant.md" })
    if ($review.Count -gt 0 -and ($posture.Count -eq 0 -or $posture[0] -notlike "*workflow-$variant.md")) {
        throw "Overlay 'workflow-agent-review-$variant' requires the '$variant' workflow posture; use -Workflow $variant or the matching agent-review variant."
    }
}

# `architecture-clean` and `architecture-vertical-slice` are alternatives for
# one area, so a set holding both must also hold `architecture-areas`, whose
# table says which area follows which.
$styles = @('clean', 'vertical-slice' | Where-Object {
    $style = $_
    @($modules | Where-Object { $_ -like "*overlays\architecture-$style.md" }).Count -gt 0
})
$areas = @($modules | Where-Object { $_ -like '*overlays\architecture-areas.md' })
if ($styles.Count -eq 2 -and $areas.Count -eq 0) {
    throw "Overlays 'architecture-clean' and 'architecture-vertical-slice' are alternatives for one area; a set holding both requires 'architecture-areas': add it with -Add."
}

# An area that follows `architecture-modular-monolith` follows one of the two
# styles as well, which says what its projects are, so a set holding it must
# hold at least one of them.
$modularMonolith = @($modules | Where-Object { $_ -like '*overlays\architecture-modular-monolith.md' })
if ($modularMonolith.Count -gt 0 -and $styles.Count -eq 0) {
    throw "An area that follows 'architecture-modular-monolith' follows 'architecture-clean' or 'architecture-vertical-slice' too; the set holds neither: use -Add architecture-clean or -Add architecture-vertical-slice."
}

# An area that follows `design-event-sourcing` follows `design-domain-model`
# and `design-cqrs` as well, so a set holding it must hold both.
$eventSourcing = @($modules | Where-Object { $_ -like '*overlays\design-event-sourcing.md' })
$lacking = @('design-domain-model', 'design-cqrs' | Where-Object {
    $name = $_
    @($modules | Where-Object { $_ -like "*overlays\$name.md" }).Count -eq 0
})
if ($eventSourcing.Count -gt 0 -and $lacking.Count -gt 0) {
    throw "An area that follows 'design-event-sourcing' follows 'design-domain-model' and 'design-cqrs' too; the set lacks $(($lacking | ForEach-Object { "'$_'" }) -join ' and '): use -Add $($lacking -join ',')."
}

# The posture the set ends up with, whether the profile or -Workflow chose it.
$setPosture = if ($posture.Count -gt 0) {
    [System.IO.Path]::GetFileNameWithoutExtension($posture[0]) -replace '^workflow-', ''
}
$setText = Format-Set $Profile $setPosture $appended

# Flags passed to -Check must describe the stamped set; picking either one
# silently would audit a set the user did not ask for.
if ($Check -and -not $fromStamp -and $stampedProfile) {
    $sameAdd = (@($appended | Sort-Object) -join ',') -eq (@($stampedAdd | Sort-Object) -join ',')
    if ($Profile -ne $stampedProfile -or "$setPosture" -ne "$stampedPosture" -or -not $sameAdd) {
        Write-Output "Flags    $setText"
        Write-Output "Stamped  $(Format-Set $stampedProfile $stampedPosture $stampedAdd)"
        throw 'The flags describe a different set than .sync-source records. Drop them to audit the stamped set, or sync with them to change it.'
    }
}

# A composition is no longer the profile, so shipping the manifest would
# misdescribe it — the consumer imports the modules directly instead.
$sources = if ($composed) { $modules } else { @($profilePath) + $modules }
$label = if ($composed) { "$Profile (composed)" } else { $Profile }

# Paths relative to the rules root (e.g. `core\coding-standards.md`), keyed
# in lower case because Windows paths compare case-insensitively.
$expected = @{}
foreach ($src in $sources) {
    $expected[$src.Substring($rulesRoot.Length).TrimStart('\', '/').ToLowerInvariant()] = $true
}

# Files a sync writes only into these four folders, directly beneath each, so
# a file there outside the set is one a past sync left behind. Files elsewhere
# under .claude/rules - path-scoped rules, nested folders - are the
# consumer's own and are never examined.
$extras = @(foreach ($folder in 'core', 'archetype', 'overlays', 'profiles') {
    $dir = Join-Path $Target ".claude\rules\$folder"
    if (-not (Test-Path $dir)) { continue }
    Get-ChildItem $dir -Filter '*.md' -File | Sort-Object Name | ForEach-Object {
        $relative = Join-Path $folder $_.Name
        if (-not $expected.ContainsKey($relative.ToLowerInvariant())) { $relative }
    }
})

# Every file this target carries or should carry, as source pathspecs.
$pathspec = @($expected.Keys) + @($extras) |
            ForEach-Object { '.claude/rules/' + $_.Replace('\', '/') }

$sourceSha = Invoke-SourceGit rev-parse HEAD

if ($Check) {
    Write-Output "Source   $(if ($sourceSha) { $sourceSha } else { '(not a git checkout)' })"
    Write-Output "Target   $(if ($targetSha) { $targetSha } else { '(no .sync-source stamp)' })"
    Write-Output "Set      $setText $(if ($fromStamp) { '(from .sync-source)' } else { '(from flags)' })"

    if ($sourceSha -and $targetSha -and $sourceSha -ne $targetSha) {
        if (-not (Invoke-SourceGit rev-parse --verify --quiet "$targetSha^{commit}")) {
            Write-Output "Target's commit is not in this checkout; fetch to list the commits between them."
        }
        else {
            $missing = @(Invoke-SourceGit log --oneline --no-decorate "$targetSha..$sourceSha" '--' $pathspec)
            $ahead = @(Invoke-SourceGit log --oneline --no-decorate "$sourceSha..$targetSha" '--' $pathspec)
            if ($missing.Count -gt 0) {
                Write-Output "Commits since the target's sync that touch its files:"
                $missing | ForEach-Object { Write-Output "         $_" }
            }
            if ($ahead.Count -gt 0) {
                Write-Output "The target was synced from $($ahead.Count) commit(s) this checkout lacks; pull before trusting the comparison."
            }
        }
    }
    Write-Output ''
}

$drift = 0
foreach ($src in $sources) {
    $relative = $src.Substring($rulesRoot.Length).TrimStart('\', '/')
    $dst = Join-Path $Target (Join-Path '.claude\rules' $relative)

    if ($Check) {
        if (-not (Test-Path $dst)) {
            Write-Output "MISSING  $relative"
            $drift++
        }
        elseif ((Get-NormalizedContent $src) -ne (Get-NormalizedContent $dst)) {
            Write-Output "DRIFT    $relative"
            $drift++
        }
        else {
            Write-Verbose "OK       $relative"
        }
    }
    else {
        New-Item -ItemType Directory -Force (Split-Path $dst) | Out-Null
        Copy-Item $src $dst -Force
        Write-Output "synced   $relative"
    }
}

if ($Check) {
    foreach ($relative in $extras) { Write-Output "EXTRA    $relative" }

    if ($drift -eq 0 -and $extras.Count -eq 0) {
        Write-Output "In sync: $($sources.Count) file(s) match '$label'."
    }
    else {
        $summary = "$drift of $($sources.Count) file(s) differ from '$label'"
        if ($extras.Count -gt 0) { $summary += "; $($extras.Count) file(s) are not in it" }
        Write-Output "$summary."
    }
    return
}

# A sync owns these four folders, so a file there outside the set is one a
# past sync left behind, and Claude Code would still load it as a rule. It is
# deleted only when the target's git can give it back: tracked, with no
# staged or unstaged change. Any other is kept and fails the sync.
# `git status` does not report a change to a file marked skip-worktree or
# assume-unchanged, so `git ls-files -v` must tag the file `H`: tracked, and
# none of those two or unmerged (`S`, a lowercase tag, `M`).
$kept = @()
foreach ($relative in $extras) {
    $gitPath = '.claude/rules/' + $relative.Replace('\', '/')
    $entry = @(Invoke-TargetGit ls-files -v '--' $gitPath)[0]
    $tracked = $LASTEXITCODE -eq 0 -and $entry
    $changes = Invoke-TargetGit status --porcelain '--' $gitPath
    $why = if (-not $tracked) { 'not tracked by git' }
           elseif ($entry -clike 'M *') { 'is unmerged' }
           elseif ($entry -cnotlike 'H *') { 'is skip-worktree or assume-unchanged' }
           elseif ($LASTEXITCODE -ne 0 -or $changes) { 'has uncommitted changes' }
    if (-not $why) {
        Remove-Item -LiteralPath (Join-Path $Target (Join-Path '.claude\rules' $relative))
        Write-Output "removed  $relative"
    }
    else {
        Write-Output "kept     $relative ($why)"
        $kept += $relative
    }
}
if ($extras.Count -gt $kept.Count) {
    Write-Output "Removed files are not in '$label'; repoint any import of one in the target's CLAUDE.md."
}

if ($sourceSha) {
    # An empty value gets no space after its colon, so no line of the stamp
    # ends in whitespace. LF and no BOM, so it reads the same in any checkout
    # of the target.
    $stampText = "$sourceSha`n"
    foreach ($field in @(('profile', $Profile), ('workflow', $setPosture), ('add', ($appended -join ', ')))) {
        $stampText += if ($field[1]) { "$($field[0]): $($field[1])`n" } else { "$($field[0]):`n" }
    }
    [System.IO.File]::WriteAllText($stampPath, $stampText)
    Write-Output "stamped  .sync-source $sourceSha $setText"
    if (Invoke-SourceGit status --porcelain '--' $pathspec) {
        Write-Warning 'Synced files have uncommitted changes in the source, which the stamped commit does not contain.'
    }
}
else {
    Write-Warning "$sourceRoot is not a git checkout, so no .sync-source stamp was written."
}

if ($composed) {
    Write-Output ''
    Write-Output 'Composed set - no profile matches it, so import these from the target CLAUDE.md:'
    foreach ($src in $modules) {
        $rel = $src.Substring($rulesRoot.Length).TrimStart('\', '/').Replace('\', '/')
        Write-Output "@.claude/rules/$rel"
    }
}

if ($kept.Count -gt 0) {
    Write-Output ''
    Write-Output "Kept files are not in '$label', and Claude Code still loads them as rules. Move a rule of the target's own to .claude/rules/project/; delete any other."
    exit 1
}
