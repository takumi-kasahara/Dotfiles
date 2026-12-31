Get-ChildItem -LiteralPath ($PSScriptRoot | Join-Path -ChildPath 'rules') -File -Filter '*.ps1' |
Where-Object { $_.BaseName -notlike '*.Tests' } |
ForEach-Object { . $_.FullName }
