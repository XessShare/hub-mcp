<#
.SYNOPSIS
  ctl auf der Steuer-Box ctl01 ausführen (Windows-Client).
.EXAMPLE
  ctl ls
  ctl a infra
  ctl st
#>
$remote = '~/.local/bin/ctl ' + ($args -join ' ')
ssh -t ctl01 $remote
