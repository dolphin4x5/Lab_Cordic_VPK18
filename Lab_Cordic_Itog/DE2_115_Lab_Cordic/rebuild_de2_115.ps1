param([string]$AlteraRoot='C:\altera\11.0sp1')
$ErrorActionPreference='Stop'
$project=$PSScriptRoot
$quartus=Join-Path $AlteraRoot 'quartus\bin'
$bash=Join-Path $quartus 'cygwin\bin\bash.exe'
$shell=(Join-Path $AlteraRoot 'nios2eds\nios2_command_shell.sh').Replace('\','/')
$app='software/Lab_ITOG_VPK18'
$image="$app/mem_init/onchip_memory2_0.hex"

Push-Location $project
try {
    & $bash $shell make -C $app all mem_init_generate
    if($LASTEXITCODE){throw 'Nios II build or memory init generation failed'}
    # Quartus II 11.0 expects one 32-bit memory word per data record.
    & $bash $shell elf2hex --input="$app/Lab_ITOG_VPK18.elf" --base=0x8000 --end=0xffff --width=32 --little-endian-mem --create-lanes=0 --record=4 --output=$image
    if($LASTEXITCODE){throw 'elf2hex failed'}
    $entry=Select-String -LiteralPath $image -Pattern '^:04180000' | Select-Object -First 1
    if(-not $entry -or $entry.Line -match '^:0418000000000000'){throw 'Missing boot instruction at CPU reset address 0xe000'}
    Copy-Item -LiteralPath $image -Destination 'onchip_memory2_0.hex' -Force
    Copy-Item -LiteralPath "$app/mem_init/hdl_sim/onchip_memory2_0.dat" -Destination 'Lab_Cordic_sim/onchip_memory2_0.dat' -Force
    & "$quartus\quartus_sh.exe" --flow compile DE2_115_Lab_Cordic
    if($LASTEXITCODE){throw 'Quartus build failed'}
} finally {
    Pop-Location
}
