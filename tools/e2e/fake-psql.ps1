# Test double for tools\e2e\Test-DbCheck.ps1: behaves like psql for Invoke-DbScalar without touching any database.
# FAKE_PSQL_OUT = text to print, FAKE_PSQL_EXIT = exit code, FAKE_PSQL_SLEEP = seconds to wait first. Arguments ($args) are ignored,
# except that FAKE_PSQL_ECHO_PW=1 prints whether PGPASSWORD reached this child (yes/no), never its value.
if ($env:FAKE_PSQL_SLEEP) { Start-Sleep -Seconds ([int]$env:FAKE_PSQL_SLEEP) }
if ($env:FAKE_PSQL_ECHO_PW -eq '1') { [Console]::Out.Write($(if ($env:PGPASSWORD) { 'yes' } else { 'no' })) }
elseif ($env:FAKE_PSQL_OUT) { [Console]::Out.Write($env:FAKE_PSQL_OUT) }
exit ([int]$env:FAKE_PSQL_EXIT)
