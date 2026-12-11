function Get-DatumNodesRecursive
{
    [CmdletBinding()]
    param
    (
        [Parameter()]
        [object]
        $AllDatumNodes = (Get-Variable -Name Datum -ValueOnly).AllNodes
    )

    $datumContainers = [System.Collections.Queue]::new()

    Write-Verbose -Message "Inspecting [$($AllDatumNodes.PSObject.Properties.Where({$_.MemberType -eq 'ScriptProperty'}).Name -join ', ')]"
    $AllDatumNodes.PSObject.Properties.Where({ $_.MemberType -eq 'ScriptProperty' }).ForEach({
            Write-Verbose -Message "Working on '$($_.Name)'."
            $val = $_.Value | Add-Member -MemberType NoteProperty -Name Name -Value $_.Name -PassThru -ErrorAction Ignore -Force
            $containerProperties = @($val.PSObject.Properties.Where({ $_.MemberType -eq 'ScriptProperty' }))
            if ($containerProperties.Count -gt 0)
            {
                Write-Verbose -Message "Adding '$($val.Name)' to the queue."
                $datumContainers.Enqueue($val)
            }
            else
            {
                Write-Verbose -Message "Adding Node '$($_.Name)'."
                $val['Name'] = $_.Name
                $val
            }
        })

    while ($datumContainers.Count -gt 0)
    {
        $currentContainer = $datumContainers.Dequeue()
        Write-Debug -Message "Working on Container '$($currentContainer.Name)'."

        $containerProperties = @($currentContainer.PSObject.Properties.Where({ $_.MemberType -eq 'ScriptProperty' }))
        foreach ($containerProperty in $containerProperties)
        {
            $val = $currentContainer.($containerProperty.Name)
            $val | Add-Member -MemberType NoteProperty -Name Name -Value $containerProperty.Name -ErrorAction Ignore
            $childProperties = @($val.PSObject.Properties.Where({ $_.MemberType -eq 'ScriptProperty' }))
            if ($childProperties.Count -gt 0)
            {
                Write-Verbose -Message "Found Container '$($containerProperty.Name)'."
                $datumContainers.Enqueue($val)
            }
            else
            {
                Write-Verbose -Message "Found Node '$($containerProperty.Name)'."
                $val['Name'] = $containerProperty.Name
                $val
            }
        }
    }
}
