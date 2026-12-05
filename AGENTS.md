# WARP Split

Stack: Windows PowerShell + Windows Forms. Sem servidor próprio.
O cliente WARP externo fornece o proxy SOCKS5 em 127.0.0.1:40000.

## Arquivos

- `WARP-Split.ps1`: detecção de navegadores, estado WARP, perfis e interface.
- `Abrir WARP Split.bat`: lançador PowerShell para uso manual.
- `setup.sh`: verificação de pré-requisitos em Git Bash no Windows.
- `THIRD_PARTY_NOTICES.md`: termos separados dos programas externos.

## Preparação e uso

Git Bash: `./setup.sh` (não abre a GUI nem modifica a VPN).
Uso manual: executar `Abrir WARP Split.bat` pelo Explorador.
Não existe build, serviço web, Docker ou .env obrigatório neste projeto.

## Verificação estática

No PowerShell, na raiz:

```powershell
$t = $null; $e = $null
[System.Management.Automation.Language.Parser]::ParseFile((Join-Path $PWD 'WARP-Split.ps1'), [ref]$t, [ref]$e) | Out-Null
if ($e.Count) { $e | Format-List; throw 'Falha de sintaxe' }
```

Git Bash: `bash -n setup.sh`. Não há suíte automatizada de VPN.

## Invariantes

- Não executar/dot-source o script para obter apenas uma análise sintática.
- GUI, conexão VPN e abertura de navegadores exigem operação autorizada.
- Preservar modo/estado anteriores e a restauração explícita do usuário.
- Perfis e estado reais ficam em LOCALAPPDATA; nunca adicioná-los ao Git.
- Não incluir cookies, registros WARP, contas ou configurações pessoais.
- Manter mensagens de uso em português e dependências externas separadas.

Contribuição: [CONTRIBUTING.md](CONTRIBUTING.md).
