@{
    PSDependOptions             = @{
        AddToPath  = $true
        Target     = 'output\RequiredModules'
        Parameters = @{
            Repository = 'PSGallery'
        }
    }

    InvokeBuild                 = 'latest'
    PSScriptAnalyzer            = 'latest'
    Pester                      = 'latest'
    Plaster                     = 'latest'
    ModuleBuilder               = 'latest'
    ChangelogManagement         = 'latest'
    Sampler                     = 'latest'
    'Sampler.GitHubTasks'       = 'latest'
    MarkdownLinkCheck           = 'latest'
    CommonTasks                 = '0.3.259'
    ComputerManagementDsc       = '10.0.0'
    JeaDsc                      = '0.7.2'
    NetworkingDsc               = '9.1.0'
    PSDesiredStateConfiguration = '2.0.8'
    SecurityPolicyDsc           = '2.10.0.0'
    FileSystemDsc               = '1.1.1'
    xPSDesiredStateConfiguration = '9.2.1'
    xWebAdministration           = '3.3.0'
    'DscResource.Common'        = 'latest'
    'DscResource.Test'          = @{
        Version    = 'latest'
        Parameters = @{
            AllowPrerelease = $true
        }
    }
    'DscResource.AnalyzerRules' = 'latest'
    xDSCResourceDesigner        = 'latest'
    'DscResource.DocGenerator'  = 'latest'
    Datum                       = 'latest'
    'Datum.ProtectedData'       = 'latest'
    'Datum.InvokeCommand'       = 'latest'
    DscBuildHelpers             = 'latest'
    ProtectedData               = 'latest'
    PlatyPS                     = 'latest'

}
