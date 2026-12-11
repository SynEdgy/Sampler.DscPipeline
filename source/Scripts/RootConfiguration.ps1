configuration RootConfiguration
{
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidUsingWriteHost', '', Justification = 'Required for UI display')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('PSAvoidGlobalVars', '', Justification = 'Required for dynamic configuration compilation')]
    [Diagnostics.CodeAnalysis.SuppressMessageAttribute('DscResource.AnalyzerRules\Measure-ParameterBlockParameterAttribute', '', Justification = 'Not a DSC resource, parameters are passed to internal script block')]
    #<importStatements>

    #Compiling MOF from RSOP cache
    $rsopCache = Get-DatumRsopCache
    $loadedModules = @(Get-Module -Name PSDesiredStateConfiguration)
    if ($loadedModules.Count -ne 1)
    {
        $loadedVersions = ($loadedModules | ForEach-Object {
            "$($_.Name) $($_.Version)"
        }) -join ', '

        throw "Expected exactly one loaded module named 'PSDesiredStateConfiguration' but found $($loadedModules.Count): $loadedVersions. Ensure only the DSC engine configured by the build is loaded before compilation."
    }
    $module = $loadedModules[0]

    & $module {
        param (
            [string]$BuildVersion,

            [string]$Environment
        )
        $Script:PSTopConfigurationName = "MOF_$($Environment)_$($BuildVersion)"
    } $buildVersion, $environment

    node $ConfigurationData.AllNodes.NodeName {
        Write-Host -Object "`r`n$('-'*75)`r`n$($Node.Name) : $($Node.NodeName) : $(&$module { $Script:PSTopConfigurationName })" -ForegroundColor Yellow

        $configurationNames = $rsopCache."$($Node.Name)".Configurations
        $global:node = $node #this makes the node variable being propagated into the configurations

        foreach ($configurationName in $configurationNames)
        {
            Write-Debug -Message "`tLooking up params for $configurationName"
            $dscError = [System.Collections.ArrayList]::new()

            $clonedProperties = $rsopCache."$($Node.Name)".$configurationName

            (Get-DscSplattedResource -ResourceName $configurationName -ExecutionName $configurationName -Properties $clonedProperties -NoInvoke).Invoke($clonedProperties)

            if ($Error[0] -and $lastError -ne $Error[0])
            {
                $lastIndex = [Math]::Max(($Error.LastIndexOf($lastError) - 1), -1)
                if ($lastIndex -gt 0)
                {
                    $Error[0..$lastIndex].Foreach{
                        if ($message = Get-DscErrorMessage -Exception $_.Exception)
                        {
                            $null = $dscError.Add($message)
                        }
                    }
                }
                else
                {
                    if ($message = Get-DscErrorMessage -Exception $Error[0].Exception)
                    {
                        $null = $dscError.Add($message)
                    }
                }
                $lastError = $Error[0]
            }

            if ($dscError.Count -gt 0)
            {
                $warningMessage = "    $($Node.Name) : $($Node.Role) ::> $configurationName "
                $n = [System.Math]::Max(1, 100 - $warningMessage.Length)
                Write-Host -Object "$warningMessage$('.' * $n)FAILED" -ForegroundColor Yellow
                $dscError.Foreach{
                    Write-Host -Object "`t$message" -ForegroundColor Yellow
                }
            }
            else
            {
                $okMessage = "    $($Node.Name) : $($Node.Role) ::> $configurationName "
                $n = [System.Math]::Max(1, 100 - $okMessage.Length)
                Write-Host -Object "$okMessage$('.' * $n)OK" -ForegroundColor Green
            }
        }
    }
}
