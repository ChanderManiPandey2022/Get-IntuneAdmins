<#
.SYNOPSIS
Retrieves members assigned to a specified Microsoft Entra ID role (e.g., Intune Administrator) using Microsoft Graph.

.DESCRIPTION
This script connects to Microsoft Graph and retrieves all members assigned to a given directory role.
It installs and imports only the required Microsoft Graph sub-modules to avoid PowerShell function limit issues.
The output includes user display name, UPN, object ID, object type, and role name.

.PARAMETER Role
Specifies the Entra ID role name to query. Default is "Intune Administrator".

.EXAMPLE
.\Get-IntuneAdmins.ps1

Runs the script and exports Intune Administrator role members to CSV.

.NOTES
Required permissions:
- RoleManagement.Read.Directory
- Directory.Read.All

Author: Chander Mani
#>

#=================User Input==============
$Role = "Intune Administrator"

# Required modules
$requiredModules = @(
    "Microsoft.Graph.Authentication",
    "Microsoft.Graph.Identity.DirectoryManagement",
    "Microsoft.Graph.Users"
)

# Install required modules if missing
foreach ($module in $requiredModules) {
    if (-not (Get-Module -ListAvailable -Name $module)) {
        Write-Host "Installing $module..." -ForegroundColor Yellow
        try {
            Install-Module $module -Scope CurrentUser -Repository PSGallery -Force -ErrorAction Stop
            Write-Host "$module installed." -ForegroundColor Green
        } catch {
            Write-Error "Failed to install ${module}: $_"
            return
        }
    }
}

# Import required modules
foreach ($module in $requiredModules) {
    try {
        Import-Module $module -ErrorAction Stop
    } catch {
        Write-Error "Failed to import ${module}: $_"
        return
    }
}

# Connect to Graph
try {
    Connect-MgGraph -Scopes "RoleManagement.Read.Directory","Directory.Read.All"
} catch {
    Write-Error "Failed to connect to Microsoft Graph: $_"
    return
}

# Get roles
$roles = Get-MgDirectoryRole

# Find role
$intuneRole = $roles | Where-Object { $_.DisplayName -eq $Role }

if (-not $intuneRole) {
    Write-Host "$Role role not found or not activated." -ForegroundColor Red
    return
}

# Get members
$members = Get-MgDirectoryRoleMember -DirectoryRoleId $intuneRole.Id

# Resolve members
$results = foreach ($member in $members) {
    try {
        $user = Get-MgUser -UserId $member.Id -ErrorAction Stop
        [PSCustomObject]@{
            DisplayName       = $user.DisplayName
            UserPrincipalName = $user.UserPrincipalName
            Id                = $user.Id
            ObjectType        = "User"
            Role              = $Role
        }
    } catch {
        [PSCustomObject]@{
            DisplayName       = "Non-user object"
            UserPrincipalName = "N/A"
            Id                = $member.Id
            ObjectType        = "Other"
            Role              = $Role
        }
    }
}

# Output
$results | Format-Table -AutoSize

# Export
$results | Export-Csv -Path "C:\temp\IntuneAdmins.csv" -NoTypeInformation