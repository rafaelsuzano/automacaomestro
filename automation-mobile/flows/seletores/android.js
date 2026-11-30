// Seletores do NavPro Android (5.0.3 hml), obtidos por inspecao com uiautomator dump.
// No Android, "id" corresponde ao resource-id.
output.sel = {
  plataforma: 'android',
  // Onboarding
  onboardingTitulo: 'tv_onboarding_title',
  onboardingFinalizar: 'bt_nav_steps_finish',
  // Login
  loginTitulo: 'Faça seu login',
  loginCpf: 'tie_first_step_login_cpf',
  loginSenha: 'tie_first_step_login_password',
  loginBotao: 'bt_first_step_login_enter_button',
  loginLoading: 'cpi_nav_button',
  loginErroCredenciais: 'Dados de acesso incorretos',
  // Home
  homeSaudacao: 'tv_applications_products_user_name',
  homeSubtitulo: 'Escolha por onde deseja navegar',
  homeBarraInferior: 'bn_main_navigation',
  homeCardNome: 'tv_application_product_name_item',
  cardHospitais: 'Hospitais',
  // HML: 'Exames agora é Painel Médico' | prod 5.0.4: 'Exames' (Maestro compara por regex)
  cardPainelMedico: 'Exames( agora é Painel Médico)?',
  cardMeuConsultorio: 'Meu Consultório',
  // Produto Hospitais (lista de selecao, observada no screenshot da execucao 20261124_102031)
  hospitaisTitulo: 'Escolha qual hospital você deseja acessar',
  hospitaisAcessar: 'Acessar',
  hospital9DeJulho: 'Hospital 9 de Julho',
  // Navegacao (no Android o voltar usa a tecla do sistema)
  voltar: ''
}
output.sel.pronto = true
