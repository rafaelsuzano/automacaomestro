# Configuração

Não há arquivo de credenciais neste projeto, de propósito.

Variáveis obrigatórias (ambiente do usuário Windows):

| Variável | Conteúdo |
|---|---|
| `MAESTRO_USERNAME` | CPF de homologação |
| `MAESTRO_PASSWORD` | senha de homologação |

Se quiser um arquivo local para uso no CI, crie `config/.env.local` (já ignorado pelo git) e carregue no pipeline como secret. Nunca faça commit dele.

## iOS

`config/ios.env.example` -> copiar para `config/ios.env.local` (ignorado pelo git) com `IOS_BUNDLE_ID`, `IOS_APP_PATH` e `IOS_SIMULATOR`. Esse arquivo nao leva credenciais; usuario e senha continuam nas variaveis `MAESTRO_USERNAME` / `MAESTRO_PASSWORD`.
