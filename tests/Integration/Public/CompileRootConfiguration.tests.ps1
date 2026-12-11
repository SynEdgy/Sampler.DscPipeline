Import-Module -Name Datum -Force

$datumPath = (Resolve-Path (Join-Path $ProjectPath 'tests\Integration\Assets\ConfigData\Datum.yml')).Path
$datum = New-DatumStructure -DefinitionFile $datumPath
$environments = $datum.AllNodes |
    Get-Member -MemberType ScriptProperty |
    Select-Object -ExpandProperty Name
$allNodes = foreach ($environment in $environments)
{
    $nodes = $datum.AllNodes.$environment |
        Get-Member -MemberType ScriptProperty |
        Select-Object -ExpandProperty Name

    foreach ($node in $nodes)
    {
        $datum.AllNodes.$environment.$node
    }
}

BeforeAll {
    Import-Module -Name DscBuildHelpers -Force
    Import-Module -Name Sampler.DscPipeline -Force

    $buildInfo = @{
        'Sampler.DscPipeline' = @{
            DscCompositeResourceModules = @(
                @{
                    Name    = 'CommonTasks'
                    Version = '0.3.259'
                }
                @{
                    Name    = 'PSDesiredStateConfiguration'
                    Version = '2.0.8'
                }
            )
        }
    }
}

Describe "'CompileRootConfiguration' Tests" -Tags FunctionalQuality {

    It "imports the configured DSC engine before initializing resource metadata" {
        $previousPSModulePath = $env:PSModulePath
        $previousEngineModules = @(Get-Module -Name PSDesiredStateConfiguration)
        $state = [pscustomobject]@{
            ModulesAtMetadataInitialization = @()
        }

        $metadataMock = {
            $state.ModulesAtMetadataInitialization =
                @(Get-Module -Name PSDesiredStateConfiguration)
            throw 'Stop after checking the DSC engine'
        }.GetNewClosure()

        try
        {
            foreach ($engineModule in @(Get-Module -Name PSDesiredStateConfiguration))
            {
                Remove-Module -ModuleInfo $engineModule -Force
            }

            Mock -CommandName Initialize-DscResourceMetaInfo `
                -MockWith $metadataMock

            {
                Invoke-Build `
                    -File $BuiltModuleBase\Tasks\CompileRootConfiguration.build.ps1 `
                    -Task CompileRootConfiguration `
                    -BuildInfo $buildInfo
            } | Should -Throw '*Stop after checking the DSC engine*'

            $state.ModulesAtMetadataInitialization | Should -HaveCount 1
            $state.ModulesAtMetadataInitialization[0].Version |
                Should -Be ([version]'2.0.8')
        }
        finally
        {
            $env:PSModulePath = $previousPSModulePath

            foreach ($engineModule in @(Get-Module -Name PSDesiredStateConfiguration))
            {
                Remove-Module -ModuleInfo $engineModule -Force
            }

            foreach ($engineModule in $previousEngineModules)
            {
                Import-Module -Name $engineModule.Path -Global -ErrorAction Stop
            }
        }
    }

    It 'fails clearly when both compatibility and configured DSC engines are loaded' {
        $previousEngineModules = @(Microsoft.PowerShell.Core\Get-Module -Name PSDesiredStateConfiguration)
        $testEngineModule = $null

        try
        {
            foreach ($engineModule in @(Microsoft.PowerShell.Core\Get-Module -Name PSDesiredStateConfiguration))
            {
                Microsoft.PowerShell.Core\Remove-Module -ModuleInfo $engineModule -Force
            }

            $testEngineModule = Import-Module `
                -Name PSDesiredStateConfiguration `
                -RequiredVersion 2.0.8 `
                -Global `
                -PassThru `
                -ErrorAction Stop

            Mock -CommandName Get-DatumRsopCache -MockWith { @{} }
            Mock -CommandName Get-Module `
                -ParameterFilter { $Name -eq 'PSDesiredStateConfiguration' } `
                -MockWith {
                    @(
                        [pscustomobject]@{
                            Name    = 'PSDesiredStateConfiguration'
                            Version = [version]'2.0.8'
                        }
                        [pscustomobject]@{
                            Name    = 'PSDesiredStateConfiguration'
                            Version = [version]'3.1.10'
                        }
                    )
                }

            $rootConfigurationPath = Join-Path $ProjectPath 'source\Scripts\RootConfiguration.ps1'
            Invoke-Expression -Command (Get-Content -Path $rootConfigurationPath -Raw)

            $Error.Clear()
            {
                RootConfiguration -ConfigurationData @{ AllNodes = @() } -OutputPath $TestDrive
            } | Should -Throw

            $engineError = $Error |
                Where-Object { $_.ToString() -like "*Expected exactly one loaded module named 'PSDesiredStateConfiguration'*" }
            $engineError | Should -Not -BeNullOrEmpty
            $engineError.Exception.Message |
                Should -Match 'Ensure only the DSC engine configured by the build is loaded'
        }
        finally
        {
            if ($testEngineModule)
            {
                Microsoft.PowerShell.Core\Remove-Module -ModuleInfo $testEngineModule -Force
            }

            foreach ($engineModule in $previousEngineModules)
            {
                Import-Module -Name $engineModule.Path -Global -ErrorAction Stop
            }
        }
    }

    It 'compiles one MOF file per configured node using the configured DSC engine' {
        $configDataDirectory = 'tests\Integration\Assets\ConfigData'
        $mofOutputFolder = 'CompileRootConfigurationTest'
        $mofOutputPath = Join-Path $OutputDirectory $mofOutputFolder
        $rsopPath = Join-Path $OutputDirectory 'RSOP'
        $previousPSModulePath = $env:PSModulePath
        $previousEngineModules = @(Get-Module -Name PSDesiredStateConfiguration)

        try
        {
            Remove-Item -Path $mofOutputPath -Recurse -Force -ErrorAction SilentlyContinue

            $env:PSModulePath = ($previousPSModulePath -split [IO.Path]::PathSeparator |
                Where-Object { $_ -ine 'C:\Program Files\WindowsPowerShell\Modules' }) -join [IO.Path]::PathSeparator

            foreach ($engineModule in $previousEngineModules)
            {
                Remove-Module -ModuleInfo $engineModule -Force
            }

            Invoke-Build `
                -File $BuiltModuleBase\Tasks\LoadDatumConfigData.build.ps1 `
                -DatumConfigDataDirectory $configDataDirectory

            Invoke-Build `
                -File $BuiltModuleBase\Tasks\CompileDatumRsop.build.ps1 `
                -Task CompileDatumRsop `
                -DatumConfigDataDirectory $configDataDirectory

            Invoke-Build `
                -File $BuiltModuleBase\Tasks\CompileRootConfiguration.build.ps1 `
                -Task CompileRootConfiguration `
                -BuildInfo $buildInfo `
                -MofOutputFolder $mofOutputFolder

            @(Get-ChildItem -Path $mofOutputPath -Filter '*.mof' -Recurse) |
                Should -HaveCount $allNodes.Count

            $engineModules = @(Get-Module -Name PSDesiredStateConfiguration)
            $engineModules | Should -HaveCount 1
            $engineModules[0].Version | Should -Be ([version]'2.0.8')
        }
        finally
        {
            foreach ($engineModule in @(Get-Module -Name PSDesiredStateConfiguration))
            {
                Remove-Module -ModuleInfo $engineModule -Force
            }

            $env:PSModulePath = $previousPSModulePath

            foreach ($engineModule in $previousEngineModules)
            {
                Import-Module -Name $engineModule.Path -Global -ErrorAction Stop
            }

            Remove-Item -Path $mofOutputPath -Recurse -Force -ErrorAction SilentlyContinue
            Remove-Item -Path $rsopPath -Recurse -Force -ErrorAction SilentlyContinue
        }
    }



}
