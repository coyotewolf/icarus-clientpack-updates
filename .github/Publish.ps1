param([Parameter(Mandatory)][string]$Version,[switch]$Publish)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
. "$PSScriptRoot/Channel.ps1"
if($Version -cnotmatch '^\d+\.\d+\.\d+\z'){throw 'Invalid release version'}
if((HexDigest "$PSScriptRoot/manager-public.xml") -cne '36815f374897f84c445dbc59659962dce97bd3ab7486f5f6f71606a217fa05ca'){throw 'Wrong trust anchor'}
$key=[Security.Cryptography.RSA]::Create()
$key.FromXmlString((Get-Content "$PSScriptRoot/manager-public.xml" -Raw))
Test-Channel . $key -Installed
$old=Read-Json manager.json
$prev=Read-Json latest.json
$tag="manager-v$Version"
$dir=(New-Item -ItemType Directory -Path (Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString('N')))).FullName
$repair=$false
if(!$Publish -and $env:GITHUB_EVENT_NAME -eq 'repository_dispatch'){
 $event=Read-Json $env:GITHUB_EVENT_PATH
 if($event.action -ceq 'check-manager' -and $event.client_payload.repair){
  if($Version -cne '1.5.0' -or $old.sha256 -cne 'ac23e4ecbe5757a38d850150befdb141e9d44c44085df851ec9693a19d5106a1' -or $event.client_payload.repair -cnotmatch '^[a-f0-9]{64}$'){throw 'Invalid repair request'}
  $repair=$true
  $tag='manager-v1.5.0-overlay-review'
 }
}
$release=gh release view $tag --json isDraft,assets,tagName|ConvertFrom-Json
if($release.tagName -cne $tag){throw 'Tag mismatch'}
$exe='ICARUS-Manager-Setup.exe'
function Fetch-Assets($TagName,$Names,$Folder){
 $flags=@()
 foreach($n in $Names){$flags+='-p';$flags+=$n}
 gh release download $TagName @flags -D $Folder
}
function Check-Remote($TagName,$Names,$Folder){
 Fetch-Assets $TagName $Names $Folder
 foreach($n in $Names){
  if((HexDigest "$Folder/$n") -cne (HexDigest "$dir/$n")){throw "Download mismatch $n"}
 }
}
if(!$repair -and !$Publish -and $Version -ceq $old.version){
 $zip="ICARUS-ClientPack-$($prev.version)-161510.zip"
 Fetch-Assets $tag @($exe,$zip,'SHA256SUMS.txt') $dir
 $expected=if($Version -ceq '1.4.3'){'8efb0ecb8455fbfd154564cf2041f441662f3ca858e4811137c1e7ef6c7a790a'}else{(Read-Json bundle.json).full}
 if((HexDigest "$dir/$zip") -cne $expected -or (HexDigest "$dir/$exe") -cne $old.sha256 -or ([version](Get-Item "$dir/$exe").VersionInfo.FileVersion).ToString(3) -cne $Version){throw 'Current assets mismatch'}
 $checks=Get-Content "$dir/SHA256SUMS.txt"
 if($checks -cnotcontains "$expected  $zip" -or $checks -cnotcontains "$($old.sha256)  $exe"){throw 'Checksums'}
 Write-Host 'PASS current signed versions and downloaded assets'
 return
}
if(!$repair -and [version]$Version -le [version]$old.version){throw 'Not an upgrade'}
$meta=@('manager.json','latest.json','catalog.json','bundle.json','SHA256SUMS.txt')
Fetch-Assets $tag $meta $dir
$m=Read-Json "$dir/manager.json";$c=Read-Json "$dir/latest.json"
if($m.version -cne $Version -or $c.version -cnotmatch '^\d+\.\d+\.\d+\z' -or $c.build -notmatch '^\d{1,12}\z'){throw 'Invalid candidate'}
$zip="ICARUS-ClientPack-$($c.version)-161510.zip"
$assets=@($exe,$zip)
$changed=$prev.version -cne $c.version
if($repair -and (!$release.isDraft -or $changed -or $m.sha256 -cne $event.client_payload.repair -or (Read-Json "$dir/bundle.json").full -cne (Read-Json bundle.json).full)){throw 'Repair candidate mismatch'}
if($changed){
 $patch="Icarus-client-$($c.build).zip"
 $clientTag="client-$($c.build)"
 $assets+=$patch
}
$all=$meta+$assets
if(Compare-Object $all @($release.assets.name) -CaseSensitive){throw 'Unexpected assets'}
Fetch-Assets $tag $assets $dir
Test-Channel $dir $key
$key.Dispose()
python -I "$PSScriptRoot/channel.py" . $dir
Write-Host "Verified manager $Version and pack $($c.version)"
if(!$Publish){return}
if($changed){
 $found=gh release list --limit 100 --json tagName,isDraft|ConvertFrom-Json|Where-Object tagName -ceq $clientTag
 if(!$found){
  gh release create $clientTag "$dir/$patch" --draft --target main --title "ClientPack $($c.version) incremental update" --notes "Automatic delta for ClientPack $($prev.version) to $($c.version). For ClientPack 1.5.3 install ICARUS-Manager-Setup.exe manually. Do not extract this incremental archive."
 }
 Check-Remote $clientTag @($patch) "$dir/check-patch"
 if(!$found -or $found.isDraft){gh release edit $clientTag --draft=false --latest=false}
 Check-Remote $clientTag @($patch) "$dir/live-patch"
}
if($release.isDraft){gh release edit $tag --draft=false --latest}
Check-Remote $tag $all "$dir/live"
if($changed){
 $archive="patches/$($prev.version).json"
 if(Test-Path $archive){throw 'Patch history already exists'}
 Copy-Item "$dir/latest.json" $archive
 git add -- $archive
}
foreach($n in 'manager.json','latest.json','catalog.json','bundle.json'){Copy-Item "$dir/$n" $n -Force}
$readme=Get-Content README.md -Raw
if($Version -eq '1.5.1'){
 $readme=$readme -replace '(?m)^- 管理器 1\.4\.0 且.*$', '- **舊版玩家請手動安裝 1.5.1**。關閉遊戲和管理器後執行上方 EXE，若仍顯示舊版模組，請按「安裝或修復」。舊版管理器的 32 MiB 下載上限無法容納本次更新。'
 $readme=$readme -replace '(?m)^- 管理器 1\.3\.0 請.*$', '- 選用記住伺服器密碼時，密碼以明文儲存在本機。請勿分享密碼檔。'
 $readme=$readme.Replace('首次安裝會將遊戲地圖鍵改為 N','保留玩家原有地圖按鍵').Replace('遊戲關閉時可選裝 CoyoteFrame','完整模組包含 CoyoteFrame，支援 LuaFrame 函式分析與報表匯出')
}
$readme.Replace("manager-v$($old.version)","manager-v$Version").Replace("ICARUS Manager $($old.version)","ICARUS Manager $Version").Replace("繁中模組包 $($prev.version)","繁中模組包 $($c.version)")|Set-Content README.md -Encoding utf8NoBOM -NoNewline
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git add manager.json latest.json catalog.json bundle.json README.md
git commit -m "Publish verified manager $Version and client $($c.version)"
git push origin HEAD:main
