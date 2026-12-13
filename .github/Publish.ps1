param([Parameter(Mandatory)][string]$Version,[switch]$Publish)
$ErrorActionPreference='Stop'
$PSNativeCommandUseErrorActionPreference=$true
if($Version -cnotmatch '^[0-9]+\.[0-9]+\.[0-9]+\z'){throw 'Bad version'}
$tag="manager-v$Version"
$exe='ICARUS-Manager-Setup.exe'
$zip='ICARUS-ClientPack-1.5.1-161510.zip'
$expectedZip='8efb0ecb8455fbfd154564cf2041f441662f3ca858e4811137c1e7ef6c7a790a'
$old=Get-Content manager.json -Raw | ConvertFrom-Json
$dir=New-Item -ItemType Directory -Path (Join-Path $env:RUNNER_TEMP ([guid]::NewGuid().ToString('N')))
$release=gh release view $tag --json isDraft,assets,tagName | ConvertFrom-Json
if($release.tagName -cne $tag){throw 'Tag mismatch'}
if($Version -ceq $old.version -and !$Publish){
 $meta=$old
}else{
 if([Version]$Version -le [Version]$old.version){throw 'Not an upgrade'}
 if(Compare-Object @($exe,$zip,'manager.json','SHA256SUMS.txt') @($release.assets.name) -CaseSensitive){throw 'Unexpected assets'}
 gh release download $tag -p manager.json -D $dir
 $meta=Get-Content "$dir/manager.json" -Raw | ConvertFrom-Json
}
if($meta.product -cne 'ICARUSManager' -or $meta.version -cne $Version -or $meta.sha256 -cnotmatch '^[a-f0-9]{64}\z'){throw 'Invalid manifest'}
$rsa=[Security.Cryptography.RSA]::Create()
$rsa.FromXmlString([IO.File]::ReadAllText("$PSScriptRoot/manager-public.xml"))
$data=[Text.Encoding]::UTF8.GetBytes((@('ICARUSManager','stable',$Version,$meta.sha256) -join [char]10))
if(!$rsa.VerifyData($data,[Convert]::FromBase64String($meta.signature),[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)){throw 'Signature mismatch'}
$rsa.Dispose()
gh release download $tag -p $exe -p $zip -p SHA256SUMS.txt -D $dir
$checks=Get-Content "$dir/SHA256SUMS.txt"
foreach($file in $exe,$zip){
 $hash=(Get-FileHash "$dir/$file").Hash.ToLowerInvariant()
 $expected=if($file -eq $exe){$meta.sha256}else{$expectedZip}
 if($hash -cne $expected -or $checks -cnotcontains "$hash  $file"){throw "Digest mismatch: $file"}
}
if(([version](Get-Item "$dir/$exe").VersionInfo.FileVersion).ToString(3) -cne $Version){throw 'Embedded version mismatch'}
Write-Host "Verified $tag RSA, EXE and ZIP"
if(!$Publish){return}
if($checks.Count -ne 2){throw 'Unexpected checksum entries'}
if($release.isDraft){gh release edit $tag --draft=false --latest}
gh release download $tag -p $exe -p $zip -D "$dir/published"
foreach($file in $exe,$zip){
 if((Get-FileHash "$dir/$file").Hash -ne (Get-FileHash "$dir/published/$file").Hash){throw 'Public download mismatch'}
}
[ordered]@{product='ICARUSManager';version=$Version;sha256=$meta.sha256;signature=$meta.signature}|ConvertTo-Json|Set-Content manager.json -Encoding utf8NoBOM
$readme=Get-Content README.md -Raw
$readme.Replace("manager-v$($old.version)","manager-v$Version").Replace("ICARUS Manager $($old.version)","ICARUS Manager $Version")|Set-Content README.md -Encoding utf8NoBOM -NoNewline
git config user.name 'github-actions[bot]'
git config user.email '41898282+github-actions[bot]@users.noreply.github.com'
git add manager.json README.md
git commit -m "Publish verified manager $Version"
git push origin HEAD:main
