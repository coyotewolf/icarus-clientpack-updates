# Shared signature formats. No candidate code is loaded here.
function Read-Json($Path){Get-Content -LiteralPath $Path -Raw -Encoding utf8 | ConvertFrom-Json}
function HexDigest($Path){(Get-FileHash -LiteralPath $Path -Algorithm SHA256).Hash.ToLowerInvariant()}
function Message($Fields){
 foreach($x in $Fields){if([string]$x -cnotmatch '^[a-zA-Z0-9._-]{1,96}\z'){throw 'Invalid signing field'}}
 return ,([Text.Encoding]::UTF8.GetBytes(($Fields -join [char]10)))
}
function ManagerData($M){Message @('ICARUSManager','stable',$M.version,$M.sha256)}
function ClientData($C){
 if($C.schema -ne 1 -or $C.product -cne 'icarus-clientpack-zhTW' -or $C.channel -cne 'stable' -or $C.build -le 0 -or $C.build -ge 1000000000000){throw 'Wrong channel'}
 Message @($C.schema,$C.product,$C.channel,$C.version,$C.build,$C.revision,$C.fromVersion,$C.fromRevision,$C.gameDataSha256,$C.sha256)
}
function BundleData($M,$C,$B){Message @('ICARUSBundle','stable',$M.version,$M.sha256,$C.version,$C.build,$C.sha256,$B.full,$B.catalog)}
function Confirm-Signature($Key,[byte[]]$Data,$Signature){
 if(!$Key.VerifyData($Data,[Convert]::FromBase64String($Signature),[Security.Cryptography.HashAlgorithmName]::SHA256,[Security.Cryptography.RSASignaturePadding]::Pkcs1)){throw 'Signature mismatch'}
}
function Test-Channel($Dir,$Key,[switch]$Installed){
 $m=Read-Json "$Dir/manager.json";$c=Read-Json "$Dir/latest.json"
 foreach($v in $m.version,$c.version){
  if($v -cnotmatch '^\d+\.\d+\.\d+\z' -or ([version]$v).ToString(3) -cne $v){throw 'Invalid version'}
 }
 if($m.product -cne 'ICARUSManager' -or $m.sha256 -cnotmatch '^[0-9a-f]{64}\z'){throw 'Invalid product'}
 Confirm-Signature $Key (ManagerData $m) $m.signature
 Confirm-Signature $Key (ClientData $c) $c.signature
 $cat=HexDigest "$Dir/catalog.json"
 if($Installed -and $m.version -ceq '1.4.3' -and $c.version -ceq '1.5.1' -and $cat -ceq '946ba589e78b73ee23d86d0808697023d60e881dfb8cafab51bd7632c0c84fb5'){return}
 $b=Read-Json "$Dir/bundle.json"
 Confirm-Signature $Key (BundleData $m $c $b) $b.signature
 if($cat -cne $b.catalog){throw 'Catalog mismatch'}
 if($Installed){return}
 $exe='ICARUS-Manager-Setup.exe';$zip="ICARUS-ClientPack-$($c.version)-161510.zip"
 if((HexDigest "$Dir/$exe") -cne $m.sha256 -or (HexDigest "$Dir/$zip") -cne $b.full){throw 'Artifact mismatch'}
 $file=Get-Item "$Dir/$exe"
 if($file.Length -gt 500MB -or ([version]$file.VersionInfo.FileVersion).ToString(3) -cne $m.version){throw 'EXE version or size'}
 $expected=@("$($m.sha256)  $exe","$($b.full)  $zip")
 $patch="Icarus-client-$($c.build).zip"
 if(Test-Path "$Dir/$patch"){
  if((HexDigest "$Dir/$patch") -cne $c.sha256){throw 'Delta digest'}
  $expected+="$($c.sha256)  $patch"
 }
 $sums=@(Get-Content "$Dir/SHA256SUMS.txt")
 if($sums.Count -ne $expected.Count -or (Compare-Object $expected $sums -CaseSensitive)){throw 'Checksums'}
}
