// Seletores do NavPro iOS.
// No iOS, "id" corresponde ao accessibilityIdentifier (XCUITest).
//
// ATENCAO: nenhum valor abaixo foi inspecionado ainda. Nao ha build iOS no projeto.
// Preencha cada PENDENTE depois de inspecionar o app no simulador com:
//     maestro --device <UDID> hierarchy      (ou: maestro studio)
// Itens marcados "(texto)" sao textos visiveis; provavelmente iguais ao Android,
// mas precisam ser confirmados na tela do iOS antes de trocar o valor.
// Enquanto houver PENDENTE, todos os fluxos iOS param no inicio com falha explicita.
var P = 'PENDENTE'
output.sel = {
  plataforma: 'ios',
  // Onboarding
  onboardingTitulo: P,
  onboardingFinalizar: P,
  // Login
  loginTitulo: P,            // (texto) Android: "Faça seu login"
  loginCpf: P,
  loginSenha: P,
  loginBotao: P,
  loginLoading: P,
  loginErroCredenciais: P,   // (texto) Android: "Dados de acesso incorretos"
  // Home
  homeSaudacao: P,
  homeSubtitulo: P,          // (texto) Android: "Escolha por onde deseja navegar"
  homeBarraInferior: P,
  homeCardNome: P,
  cardHospitais: P,          // (texto) Android: "Hospitais"
  cardPainelMedico: P,       // (texto) Android: "Exames agora é Painel Médico"
  cardMeuConsultorio: P,     // (texto) Android: "Meu Consultório"
  // Produto Hospitais
  hospitaisTitulo: P,        // (texto) Android: "Escolha qual hospital você deseja acessar"
  hospitaisAcessar: P,       // (texto) Android: "Acessar"
  hospital9DeJulho: P,       // (texto) Android: "Hospital 9 de Julho"
  // Navegacao: iOS nao tem tecla voltar; informar o id/texto do botao voltar do app
  voltar: P
}
var pendentes = []
for (var k in output.sel) { if (output.sel[k] === P) pendentes.push(k) }
output.sel.pronto = pendentes.length === 0
if (pendentes.length > 0) {
  console.log('[NavPro] Seletores iOS pendentes de inspecao: ' + pendentes.join(', '))
}
