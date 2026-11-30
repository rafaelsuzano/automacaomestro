# Automação mobile NavPro (Maestro)

Automação do fluxo de autenticação do **NavPro 5.0.3 (hml – migração APIM)** com Maestro.

## App analisado

| Item | Valor |
|---|---|
| APK | `NavPro-5.0.3-5030000-hml-migracao-apim.apk` |
| Package | `br.com.dasa.hospitais.patientmonitor.hml` |
| Versão | 5.0.3 (versionCode 5030000) |
| minSdk / targetSdk | 24 / 36 |
| Activity inicial | `com.patientmonitor.features.splash.activity.AppSplashActivity` |
| Libs nativas | nenhuma (funciona em emulador x86_64) |
| Emulador usado | AVD `NavPro_API34` (Android 14, x86_64) |

## Telas e seletores (obtidos por inspeção com `uiautomator dump`)

**Onboarding** (`LoginOnboardingActivity`, 3 páginas, avanço por swipe)
- Título: `tv_onboarding_title`
- Botão final "Ir para tela de login": `bt_nav_steps_finish` (só aparece na 3ª página)

**Login** (`LoginActivity`)
| Elemento | resource-id | Observação |
|---|---|---|
| Título "Faça seu login" | (texto) | |
| CPF | `tie_first_step_login_cpf` | hint "Informe seu CPF" |
| Senha | `tie_first_step_login_password` | `password=true` |
| Mostrar senha | `text_input_end_icon` | desc "Show password" |
| Lembrar de mim | `sw_remember_login` | ligado por padrão |
| Esqueceu sua senha? | `tv_first_step_login_forgot_password` | |
| Botão "Próximo" | `bt_first_step_login_enter_button` | **desabilitado** com campos vazios |

**Home pós-login** (observada na build mais nova que estava no emulador, ainda não confirmada na 5.0.3)
- Saudação: `tv_applications_products_user_name` ("Olá, …")
- Barra inferior: `nav_main_home`, `nav_main_patient_container`, `nav_main_notification`, `nav_main_account`

## Estrutura

```
automation-mobile/
├── flows/
│   ├── seletores/android.js             # seletores Android (inspecionados)
│   ├── seletores/ios.js                 # seletores iOS (pendentes de inspecao)
│   ├── subflows/carregar_seletores.yaml # escolhe os seletores pela plataforma
│   ├── subflows/voltar.yaml             # voltar (Android: back / iOS: botao)
│   ├── subflows/abrir_tela_login.yaml   # clearState + onboarding + tela de login
│   ├── subflows/fazer_login.yaml        # login completo ate a home carregada
│   ├── 01_login.yaml
│   ├── 02_login_invalido.yaml           # valida "Dados de acesso incorretos"
│   ├── 03_campos_obrigatorios.yaml      # botao "Proximo" desabilitado
│   ├── 05_home_hospitais.yaml           # card "Hospitais"
│   ├── 06_home_painel_medico.yaml       # card "Exames agora é Painel Médico"
│   └── 07_home_meu_consultorio.yaml     # card "Meu Consultório"
├── config/README.md
├── scripts/            # setup e inspeção (adb) – não contêm credenciais
├── evidencias/
├── reports/            # um subdiretório por execução (JUnit, logs, screenshots)
├── logs/               # dumps de inspeção
├── run_tests.bat                        # Android (Windows)
├── scripts/run_tests_ios.sh             # iOS (macOS)
├── scripts/mapear_ios.ps1               # inspecao das telas iOS (pwsh no macOS)
├── README.md
└── .gitignore
```

## Pré-requisitos

1. Android SDK com o AVD `NavPro_API34` e Maestro em `C:\maestro\bin\maestro.bat` (detectado automaticamente por `scripts\env.bat`).
2. Credenciais de **homologação** como variáveis de ambiente do usuário:
   ```bat
   setx MAESTRO_USERNAME "CPF_DE_HOMOLOGACAO"
   setx MAESTRO_PASSWORD "SENHA_DE_HOMOLOGACAO"
   ```
   Abra um terminal novo depois do `setx`.

## Como executar

```bat
cd C:\repo\DASA\APP\automation-mobile
scripts\01_setup_emulador.bat      &rem sobe o emulador (se necessário)
scripts\02_instalar_apk.bat        &rem reinstala o APK 5.0.3 (apaga dados do app)
run_tests.bat                      &rem todos os cenários
run_tests.bat 01_login             &rem um cenário só
```

Ou direto com o Maestro:
```bat
maestro test flows\01_login.yaml -e MAESTRO_APP_ID=br.com.dasa.hospitais.patientmonitor.hml -e MAESTRO_USERNAME="%MAESTRO_USERNAME%" -e MAESTRO_PASSWORD="%MAESTRO_PASSWORD%" --format junit --output reports\01_login.xml
```

Cada execução de `run_tests.bat` grava em `reports\run_<data_hora>\`:
`<cenario>.xml` (JUnit com status e tempo), `<cenario>.log`, `<cenario>\` (screenshots/artefatos do Maestro) e `summary.txt`.

## Android e iOS

Os mesmos cenários (`flows/0*.yaml`) rodam nas duas plataformas. O que muda por plataforma fica isolado:

| Item | Android | iOS |
|---|---|---|
| App em teste | `${MAESTRO_APP_ID}` = `br.com.dasa.hospitais.patientmonitor.hml` (definido pelo `run_tests.ps1`) | `${MAESTRO_APP_ID}` = `IOS_BUNDLE_ID` de `config/ios.env.local` |
| Seletores | `flows/seletores/android.js` (inspecionados) | `flows/seletores/ios.js` (**pendentes de inspeção**) |
| Voltar | tecla do sistema (`back`) | botão voltar do app (`sel.voltar`) — `flows/subflows/voltar.yaml` |
| Executor | `run_tests.bat` (Windows + emulador) | `scripts/run_tests_ios.sh` (macOS + Xcode + simulador) |
| Relatório | HTML automático | JUnit + evidências; HTML via `gerar_relatorio.bat` no Windows |

Como funciona: `subflows/carregar_seletores.yaml` é o primeiro passo de todo cenário. Ele roda o `.js` da plataforma detectada (`when: platform`) e preenche `${output.sel.*}`, usado em todos os `id:`/textos. No iOS, `id` corresponde ao `accessibilityIdentifier`.

**Trava de segurança:** enquanto `flows/seletores/ios.js` tiver algum valor `PENDENTE`, os cenários iOS falham já no primeiro passo (`assertTrue ${output.sel.pronto}`) e o `summary.txt` indica "seletores iOS pendentes". Nenhum seletor iOS foi presumido.

### Preparar o iOS (uma vez, em um Mac)

1. Xcode + simulador, PowerShell 7 (`brew install --cask powershell`) e Maestro (`curl -Ls "https://get.maestro.mobile.dev" | bash`).
2. Build **de simulador** do NavPro hml (`.app` ou `.zip` com o `.app`). Um `.ipa` de distribuição não instala no simulador.
3. `cp config/ios.env.example config/ios.env.local` e preencher `IOS_BUNDLE_ID`, `IOS_APP_PATH`, `IOS_SIMULATOR`.
4. Abrir o app no simulador em cada tela (onboarding, login, home) e rodar `pwsh ./scripts/mapear_ios.ps1 onboarding` / `login` / `home`.
5. Preencher `flows/seletores/ios.js` com os identificadores encontrados (`logs/ios_hierarchy_*.json`). Se algum campo não tiver `accessibilityIdentifier`, pedir ao time do app para incluir (ou usar o texto visível, conferido na tela).

### Executar no iOS

```bash
export MAESTRO_USERNAME="CPF_DE_HOMOLOGACAO"
export MAESTRO_PASSWORD="SENHA_DE_HOMOLOGACAO"
./scripts/run_tests_ios.sh              # todos os cenarios
./scripts/run_tests_ios.sh 01_login     # um cenario
```

Direto com o Maestro:
```bash
maestro --device <UDID> test flows/01_login.yaml -e MAESTRO_APP_ID=<bundle_id> \
  -e MAESTRO_USERNAME="$MAESTRO_USERNAME" -e MAESTRO_PASSWORD="$MAESTRO_PASSWORD"
```

Saída: `reports/run_ios_<data_hora>/` e `evidencias/run_ios_<data_hora>/`, mesmo formato do Android (`summary.txt`, JUnit, logs com CPF/senha mascarados). As máscaras de imagem de `config/mascaras.json` são só do Android (`"plataforma": "android"`); para iOS, adicionar entradas com `"plataforma": "ios"` após a primeira execução.

> Execução direta com Maestro no **Android** agora também precisa de `-e MAESTRO_APP_ID=br.com.dasa.hospitais.patientmonitor.hml` (o `run_tests.bat` já define).

## Home (cards de produtos)

`ll_application_product_container_item` / `tv_application_product_name_item`:
Hospitais · Exames agora é Painel Médico · Meu Consultório · COA - Consulta Online Agora · Meus Pagamentos.

## Configuração local (`config\.env.local`)

Copie `config\.env.example` para `config\.env.local` (fora do git) e preencha:

| Chave | Uso |
|---|---|
| `APK_PATH` | Caminho do APK instalado pelo executor e pelo `scripts\02_instalar_apk.bat` |
| `APP_VERSION` | Versão esperada; reinstala o APK se a instalada for diferente |
| `MAESTRO_USERS` | Lista `usuario|senha;usuario2|senha2` — uma rodada completa (todos os cenários + relatório) por usuário, em `reports\run_<data_hora>_u<N>` |
| `MAESTRO_USERNAME` / `MAESTRO_PASSWORD` | Usuário único, usado se `MAESTRO_USERS` estiver vazio |

Variáveis de ambiente do Windows têm prioridade sobre o arquivo. O Maestro Studio não lê este arquivo: nele, defina as variáveis em **Env**.

## O que o executor faz

1. Carrega APK, versão, app e usuários (processo → usuário → máquina → `config\.env.local`).
1. **Encerra o Maestro Studio e processos Maestro abertos** e libera `%USERPROFILE%\.maestro\sessions` (evita "outro processo bloqueou parte do arquivo"). Para manter o Studio aberto: `set MAESTRO_KEEP_STUDIO=1`.
2. Liga o emulador `NavPro_API34` se necessário e espera o boot.
3. **Garante a versão 5.0.3** do app (reinstala se encontrar outra).
4. Roda cada cenário, repete 1x apenas em falha de infraestrutura do driver.
5. **Mascara CPF e senha** (`***`) em todos os artefatos do Maestro.
6. Copia screenshots para `evidencias\run_<data_hora>\` e grava `summary.txt` (status, tempo, tentativas).
7. **Gera o relatório HTML** (`reports\run_<data_hora>\relatorio.html` e `reports\relatorio_ultima_execucao.html`) e abre no navegador.

## Relatório

Gerado automaticamente ao fim de `run_tests.bat`. Para regenerar: `gerar_relatorio.bat` (última execução) ou `gerar_relatorio.bat reports\run_<data_hora>`.

Cenários em **BDD (Gherkin pt-BR)**: cada fluxo tem um bloco `# Gherkin:` no cabeçalho (Funcionalidade / Cenário / Dado / Quando / Então). O relatório exibe esse bloco em cada cenário, marcado com `@plataforma @pass|fail`, e grava `reports\run_<data_hora>\bdd\<funcionalidade>.feature`. Ao criar um fluxo novo, escreva o bloco Gherkin junto.

Conteúdo: resumo PASS/FAIL, tempo e tentativas por cenário, etapa e mensagem de erro nas falhas, o que cada cenário valida (bloco `# Valida:` no topo de cada YAML), screenshots com CPF/CRM mascarados (`config\mascaras.json`) e achados conhecidos (`config\achados.md`).

## Segurança das credenciais

- Nada de credencial em YAML ou scripts; o `run_tests.bat` só verifica se as variáveis existem.
- Os comandos `inputText` usam `label`, então o console do Maestro mostra "Digitar senha (oculta)" e não o valor.
- `reports/`, `logs/` e `evidencias/` estão no `.gitignore`.
- O cenário 02 usa o usuário de homologação com uma senha propositalmente errada (sem dados de pacientes).

## Achados

- **Senha em texto claro no logcat (build hml):** o `OkHttpClient` registra o corpo da requisição de login (`username`, `password`) com nível BODY. Verificar se o interceptor de log está desligado nas builds de produção.
- **Home sem cards (intermitente, 5.0.3):** `GET /applications` retorna 200 com dados, mas a lista de produtos não é desenhada (área em branco, sem loading). Os fluxos registram `DEFEITO_home_sem_cards.png`, reabrem o app uma vez e marcam a observação no `summary.txt`.
- **Login sem resposta no hml:** o `POST` de autenticação no `gateway-apim-hml01` às vezes não responde; o botão fica em loading indefinidamente, sem timeout nem mensagem ao usuário. Timeout dos testes ampliado para 90s.
- Indicador de carregamento do botão: `cpi_nav_button` (cenário 04).
- O AVD voltava para um snapshot com a versão 4.9.10; o executor agora força a 5.0.3.

## Pendências (ainda não validadas em execução)

- **01**: as telas intermediárias pós-login (termos, seleção de hospital, permissão de notificação, biometria) ainda não foram vistas na 5.0.3; hoje o fluxo valida a saída da tela de login e registra a tela seguinte. A asserção final da home é adicionada depois da 1ª execução real.
- **02**: mensagem de erro exata ainda não capturada; a asserção será adicionada com o texto real.
- **03**: o app não mostra mensagem de obrigatoriedade na tela inicial; a obrigatoriedade é feita desabilitando o botão "Próximo". Isso é validado com `enabled: false`.
- **04 (carregamento)**: id do indicador de loading ainda não identificado.
