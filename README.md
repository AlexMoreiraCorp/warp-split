# WARP Split

Painel Windows para abrir navegadores selecionados pelo proxy local do
Cloudflare WARP. Código próprio de Alex Moreira, com atribuição
**Alex Moreira Productions**.

## Requisitos

- Windows com Windows PowerShell e .NET/Windows Forms.
- Cloudflare WARP instalado separadamente em seu local padrão de Program Files.
- Cliente e política WARP que disponibilizem o modo proxy local.
- Chrome, Edge, Brave, Firefox, Opera ou Vivaldi instalado em local reconhecido.

O WARP e os navegadores não são incluídos neste repositório. Este projeto não é
um produto oficial da Cloudflare nem substitui o cliente WARP.

## Início rápido

Baixe ou clone o repositório. Em Git Bash no Windows, `./setup.sh` confere os
pré-requisitos sem instalar serviços, abrir navegadores ou mudar a VPN.
Depois, execute **Abrir WARP Split.bat**. O lançador usa ExecutionPolicy Bypass
somente para esse processo do PowerShell; revise o script antes de executar.

1. Marque os navegadores desejados.
2. Clique em **Ativar split e abrir selecionados**.
3. Para voltar, feche essas janelas e use **Restaurar o modo anterior do WARP**.

A ativação altera o modo do cliente WARP para proxy na porta local 40000 e salva
o modo/estado anteriores. Não é split tunneling por executável. Os aplicativos
não configurados para usar esse proxy seguem sua própria configuração de rede;
não há garantia de que este painel substitua as políticas de outras VPNs.

## Perfis e privacidade

Os perfis WARP são novos e separados dos perfis habituais: cookies, sessões e
extensões existentes não são copiados. O estado fica em
`%LOCALAPPDATA%\WarpBrowserSplit\previous-warp-state.json`, e os perfis em
`%LOCALAPPDATA%\WarpBrowserSplit\Profiles`. Esses dados de execução não fazem
parte do repositório. O tráfego do navegador usa o serviço Cloudflare configurado
pelo usuário, sujeito aos termos e políticas desse serviço.

A restauração pode ser recusada se o estado salvo estiver ausente ou contiver
um modo desconhecido. Não apague o estado salvo antes de restaurar. Não há
telemetria própria implementada no painel.

## Desenvolvimento e verificações

Veja [AGENTS.md](AGENTS.md) para arquivos e análise de sintaxe sem executar a
interface. A análise sintática passou na preparação desta publicação; sessões
reais de VPN/navegador e a restauração não foram homologadas por esse teste.

## Usando com Codex

O projeto inclui [AGENTS.md](AGENTS.md) com arquitetura e comandos verificáveis.
Testes de conexão/VPN devem ser feitos somente em um ambiente autorizado.

## Licença

MIT para o código próprio: [LICENSE](LICENSE). Componentes externos mantêm seus
termos: [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
A licença e a atribuição dos commits não garantem aceitação em programas de terceiros.
Contribuições: [CONTRIBUTING.md](CONTRIBUTING.md).
