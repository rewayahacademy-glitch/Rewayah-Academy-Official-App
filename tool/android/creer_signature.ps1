# Cree la signature definitive de l'application Android, sur l'ordinateur du
# directeur. A lancer une seule fois. Rien n'est envoye nulle part.
$ErrorActionPreference = 'Stop'
# Hors de Documents, que OneDrive copie souvent sur internet.
$dossier = Join-Path $env:USERPROFILE 'Rewayah-signature-Android'
function Finir($message) {
  Write-Host ''
  Write-Host $message
  Read-Host 'Appuyez sur Entree pour fermer' | Out-Null
  exit 1
}
$cle = Join-Path $dossier 'rewayah.jks'
if (Test-Path $cle) {
  Finir "La signature existe deja dans $dossier. Rien n'a ete change : ne la recreez jamais."
}

$pistes = @()
$trouve = Get-Command keytool -ErrorAction SilentlyContinue
if ($trouve) { $pistes += $trouve.Source }
if ($env:JAVA_HOME) { $pistes += "$env:JAVA_HOME\bin\keytool.exe" }
$pistes += "$env:ProgramFiles\Android\Android Studio\jbr\bin\keytool.exe"
$pistes += Get-ChildItem "$env:ProgramFiles\Java", "$env:ProgramFiles\Eclipse Adoptium", "$env:ProgramFiles\Microsoft" -Directory -ErrorAction SilentlyContinue |
  ForEach-Object { Join-Path $_.FullName 'bin\keytool.exe' }
$keytool = $pistes | Where-Object { Test-Path $_ } | Select-Object -First 1
if (-not $keytool) {
  Finir "Il manque Java sur cet ordinateur. Rien n'a ete cree. Dites-le au pilote."
}

New-Item -ItemType Directory -Force $dossier | Out-Null
$octets = New-Object byte[] 24
[Security.Cryptography.RandomNumberGenerator]::Create().GetBytes($octets)
$env:REWAYAH_MDP = -join ($octets | ForEach-Object { $_.ToString('x2') })
# keytool ecrit ses messages sur la sortie d'erreur : ce n'est pas un echec.
$ErrorActionPreference = 'Continue'
& $keytool -genkeypair -keystore $cle -storetype PKCS12 -alias rewayah -keyalg RSA -keysize 4096 -validity 10950 -dname 'CN=Rewayah Academy' '-storepass:env' REWAYAH_MDP '-keypass:env' REWAYAH_MDP
$code = $LASTEXITCODE
$ErrorActionPreference = 'Stop'
if ($code -ne 0 -or -not (Test-Path $cle)) {
  Remove-Item Env:REWAYAH_MDP
  Finir "La signature n'a pas ete creee. Dites-le au pilote."
}
Set-Content -Encoding ascii (Join-Path $dossier 'ANDROID_SIGNATURE_MOT_DE_PASSE.txt') $env:REWAYAH_MDP -NoNewline
Set-Content -Encoding ascii (Join-Path $dossier 'ANDROID_SIGNATURE_BASE64.txt') ([Convert]::ToBase64String([IO.File]::ReadAllBytes($cle))) -NoNewline
Remove-Item Env:REWAYAH_MDP

Write-Host ''
Write-Host "C'est fait. Le dossier s'ouvre : $dossier"
Write-Host "Copiez tout ce dossier sur une cle USB. Ne l'envoyez a personne, a aucun agent."
Invoke-Item $dossier
Read-Host 'Appuyez sur Entree pour fermer' | Out-Null
