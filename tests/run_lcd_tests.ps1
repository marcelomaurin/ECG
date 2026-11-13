param(
    [string]$CompilerDirectory = 'C:\Program Files\Microsoft Visual Studio\2022\Community\VC\Tools\MSVC\14.40.33807',
    [string]$WindowsSDK = 'C:\Program Files (x86)\Windows Kits\10',
    [string]$SDKVersion = '10.0.22621.0',
    [string]$OutputDirectory = (Join-Path ([IO.Path]::GetTempPath()) ('ecg-lcd-' + [guid]::NewGuid().ToString('N')))
)
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot
$compiler = Join-Path $CompilerDirectory 'bin\Hostx64\x64\cl.exe'
if (!(Test-Path -LiteralPath $compiler)) { throw 'Informe o diretorio do compilador MSVC em -CompilerDirectory.' }
New-Item -ItemType Directory -Force -Path $OutputDirectory | Out-Null
$outputPath = (Resolve-Path -LiteralPath $OutputDirectory).Path
$previousInclude = $env:INCLUDE
$previousLib = $env:LIB
$previousPath = $env:PATH
try {
    $env:INCLUDE = "$CompilerDirectory\include;$WindowsSDK\Include\$SDKVersion\ucrt;$WindowsSDK\Include\$SDKVersion\shared;$WindowsSDK\Include\$SDKVersion\um"
    $env:LIB = "$CompilerDirectory\lib\x64;$WindowsSDK\Lib\$SDKVersion\ucrt\x64;$WindowsSDK\Lib\$SDKVersion\um\x64"
    $env:PATH = "$CompilerDirectory\bin\Hostx64\x64;$previousPath"
    & $compiler /nologo /EHsc /std:c++14 /MT /W4 /D_CRT_SECURE_NO_WARNINGS `
        ('/I' + (Join-Path $PSScriptRoot 'lcd_fakes')) `
        ('/I' + (Join-Path $projectRoot 'firmware\arduino_ad8232')) `
        ('/Fe' + (Join-Path $outputPath 'test_ecglcd.exe')) `
        ('/Fo' + (Join-Path $outputPath 'test_ecglcd.obj')) `
        (Join-Path $PSScriptRoot 'test_ecglcd.cpp')
    if ($LASTEXITCODE -ne 0) { throw 'Falha ao compilar os testes do LCD.' }
    & (Join-Path $outputPath 'test_ecglcd.exe')
    if ($LASTEXITCODE -ne 0) { throw 'Falha nos testes do LCD.' }
} finally {
    $env:INCLUDE = $previousInclude
    $env:LIB = $previousLib
    $env:PATH = $previousPath
}
